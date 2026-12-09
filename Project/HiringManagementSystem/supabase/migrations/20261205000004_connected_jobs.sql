-- Security invoker keeps the normal jobs RLS policy in force. HR workspaces
-- filter to assigned work even when the same published jobs are discoverable.
create function public.list_recruitment_jobs(p_hr boolean, p_offset integer default 0)
returns setof public.jobs
language sql
stable
security invoker
set search_path = ''
as $$
  select j.* from public.jobs j
  where case when p_hr then
    public.has_job_permission(j.job_id, 'jobs:read')
    or public.has_job_permission(j.job_id, 'jobs:write')
    or public.has_job_permission(j.job_id, 'applications:review')
  else j.status = 'published' and j.application_deadline_utc > pg_catalog.now()
  end
  order by j.updated_at desc, j.job_id
  limit 25 offset greatest(p_offset, 0);
$$;
revoke all on function public.list_recruitment_jobs(boolean, integer) from public, anon, authenticated;
grant execute on function public.list_recruitment_jobs(boolean, integer) to authenticated;

create function public.change_recruitment_job(
  p_job_id text,
  p_action text,
  p_expected_version integer,
  p_request_id text,
  p_draft jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  membership public.org_memberships;
  job public.jobs;
  original_status text;
  command jsonb := pg_catalog.jsonb_build_object('job', p_job_id, 'action', p_action,
    'version', p_expected_version, 'draft', p_draft);
  receipt jsonb;
  heading text;
  body text;
  deadline timestamptz;
  draft_requirements jsonb;
  fields jsonb;
begin
  if p_job_id is null or p_job_id !~ '^[A-Za-z0-9_-]{3,64}$'
     or p_request_id is null or p_request_id !~ '^[A-Za-z0-9_-]{3,80}$'
     or p_action is null or p_action not in ('save', 'publish', 'close')
     or (p_draft is not null and pg_catalog.octet_length(p_draft::text) > 64000) then
    raise sqlstate '22023' using message = 'Invalid job command.';
  end if;

  -- Creating jobs requires manager authority. Take a membership lock so a
  -- concurrent membership change is ordered with the transaction.
  select * into membership
  from public.org_memberships m
  where m.user_id = actor and m.role = 'hrManager'
    and (select count(*) from public.org_memberships all_orgs
      where all_orgs.user_id = actor) = 1
  for share;
  if not found then
    raise sqlstate '42501' using message = 'Job changes require manager access.';
  end if;

  -- The unique key serializes concurrent duplicates. An exception rolls back
  -- both the idempotency row and the job/audit writes.
  insert into public.idempotency_ledger (actor_id, operation, request_id, response_json)
  values (actor, 'changeRecruitmentJob', p_request_id, '{}'::jsonb)
  on conflict do nothing;
  if not found then
    select l.response_json into receipt from public.idempotency_ledger l
    where l.actor_id = actor and l.operation = 'changeRecruitmentJob' and l.request_id = p_request_id;
    if receipt->'command' is distinct from command
       or receipt->'job'->>'organization_id' is distinct from membership.organization_id then
      raise sqlstate 'PT409' using message = 'This request ID already belongs to a different job change.';
    end if;
    return receipt->'job';
  end if;

  select * into job from public.jobs j where j.job_id = p_job_id for update;
  if found then
    if job.organization_id <> membership.organization_id then
      raise sqlstate '42501' using message = 'Access to this job is unavailable.';
    end if;
    if p_expected_version is distinct from job.version then
      raise sqlstate 'PT409' using message = 'This job changed. Refresh before trying again.';
    end if;
    original_status := job.status;
  elsif p_action <> 'save' or p_expected_version is not null then
    raise sqlstate 'PT404' using message = 'This job is unavailable.';
  end if;

  if p_action = 'save' then
    heading := pg_catalog.btrim(p_draft->>'title');
    body := pg_catalog.btrim(p_draft->>'description');
    draft_requirements := p_draft->'requirements';
    fields := p_draft->'form_fields';
    if original_status is not null and original_status <> 'draft' then
      raise sqlstate 'PT409' using message = 'Only a draft job can be edited.';
    end if;
    if heading is null or pg_catalog.char_length(heading) not between 3 and 100
       or body is null or pg_catalog.char_length(body) > 12000
       or pg_catalog.char_length(p_draft->>'instructions') > 5000
       or p_draft->>'category' is null or p_draft->>'category' not in ('technical', 'business')
       or pg_catalog.jsonb_typeof(draft_requirements) is distinct from 'array'
       or pg_catalog.jsonb_typeof(fields) is distinct from 'array' then
      raise sqlstate '22023' using message = 'Check the job title, category and form configuration.';
    end if;
    deadline := (p_draft->>'application_deadline_utc')::timestamptz;
    if deadline is null or not pg_catalog.isfinite(deadline)
       or pg_catalog.jsonb_array_length(draft_requirements) > 50 or pg_catalog.jsonb_array_length(fields) > 50
       or exists (
         select 1 from pg_catalog.jsonb_array_elements(draft_requirements) r
         where coalesce(r->>'requirementId', '') !~ '^[A-Za-z0-9_-]{1,64}$'
           or coalesce(pg_catalog.btrim(r->>'label'), '') = ''
           or coalesce(pg_catalog.btrim(r->>'rubric'), '') = ''
           or coalesce(r->>'type', '') not in ('required', 'preferred')
           or coalesce(r->>'order', '') !~ '^[1-9][0-9]{0,3}$'
           or pg_catalog.jsonb_typeof(r->'order') is distinct from 'number'
       ) or exists (
         select 1 from pg_catalog.jsonb_array_elements(draft_requirements) r
         group by r->>'requirementId' having count(*) > 1
       ) or exists (
         select 1 from pg_catalog.jsonb_array_elements(fields) f
         where coalesce(f->>'fieldId', '') !~ '^[A-Za-z0-9_-]{1,64}$'
           or coalesce(pg_catalog.btrim(f->>'prompt'), '') = ''
           or coalesce(f->>'type', '') not in ('shortText', 'longText', 'singleSelect', 'boolean')
           or pg_catalog.jsonb_typeof(f->'required') is distinct from 'boolean'
           or case when pg_catalog.jsonb_typeof(f->'options') = 'array' then
              exists (
                select 1 from pg_catalog.jsonb_array_elements(f->'options') o
                where pg_catalog.jsonb_typeof(o) <> 'string' or pg_catalog.btrim(o #>> '{}') = ''
              ) or (f->>'type' = 'singleSelect' and (
                select count(distinct pg_catalog.btrim(o))
                from pg_catalog.jsonb_array_elements_text(f->'options') o
              ) < 2)
            else true end
       ) or exists (
         select 1 from pg_catalog.jsonb_array_elements(fields) f
         group by f->>'fieldId' having count(*) > 1
       ) then
      raise sqlstate '22023' using message = 'Check the application deadline, requirements and questions.';
    end if;

    if original_status is null then
      insert into public.jobs (job_id, organization_id, title, description, category,
        requirements, form_fields, instructions, application_deadline_utc, status)
      values (p_job_id, membership.organization_id, heading, body, p_draft->>'category',
        draft_requirements, fields, p_draft->>'instructions', deadline, 'draft')
      returning * into job;
    else
      update public.jobs j set title = heading, description = body, category = p_draft->>'category',
        requirements = draft_requirements, form_fields = fields,
        instructions = p_draft->>'instructions', application_deadline_utc = deadline,
        version = j.version + 1, updated_at = pg_catalog.now()
      where j.job_id = p_job_id returning * into job;
    end if;
  else
    if p_action = 'publish' then
      if job.status <> 'draft' then
        raise sqlstate 'PT409' using message = 'Only a draft job can be published.';
      end if;
      if job.application_deadline_utc <= pg_catalog.now()
         or pg_catalog.btrim(job.description) = ''
         or pg_catalog.jsonb_typeof(job.requirements) <> 'array'
         or job.requirements = '[]'::jsonb then
        raise sqlstate '22023' using message = 'Publishing requires a description, requirements and a future deadline.';
      end if;
    elsif job.status <> 'published' then
      raise sqlstate 'PT409' using message = 'Only a published job can be closed.';
    end if;

    update public.jobs j set status = case when p_action = 'publish' then 'published' else 'closed' end,
      version = j.version + 1, updated_at = pg_catalog.now()
    where j.job_id = p_job_id returning * into job;
  end if;

  insert into public.audit_events (audit_id, action, target_type, target_id, actor_id,
    previous_state, new_state, correlation_id)
  values (pg_catalog.gen_random_uuid()::text, p_action, 'job', p_job_id, actor, original_status,
    job.status, p_request_id);

  receipt := pg_catalog.to_jsonb(job);
  update public.idempotency_ledger l set response_json = pg_catalog.jsonb_build_object(
    'command', command, 'job', receipt)
  where l.actor_id = actor and l.operation = 'changeRecruitmentJob' and l.request_id = p_request_id;
  return receipt;
end;
$$;
revoke all on function public.change_recruitment_job(text, text, integer, text, jsonb)
  from public, anon, authenticated;
grant execute on function public.change_recruitment_job(text, text, integer, text, jsonb)
  to authenticated;

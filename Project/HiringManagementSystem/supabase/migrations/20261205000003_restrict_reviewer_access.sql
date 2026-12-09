-- Assignments are managed by provisioning. The keys prevent an assignment from
-- pairing a job with a membership from a different organization.
alter table public.jobs
  add constraint jobs_organization_job_unique unique (organization_id, job_id);

create table public.job_assignments (
  organization_id text not null,
  job_id text not null,
  user_id uuid not null,
  primary key (organization_id, job_id, user_id),
  foreign key (organization_id, job_id)
    references public.jobs (organization_id, job_id) on delete cascade,
  foreign key (organization_id, user_id)
    references public.org_memberships (organization_id, user_id) on delete cascade
);
alter table public.job_assignments enable row level security;
revoke all on public.job_assignments from public, anon, authenticated;
grant select, insert, update, delete on public.job_assignments to service_role;

create function public.has_job_permission(p_job_id text, p_permission text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.jobs j
    join public.org_memberships m on m.organization_id = j.organization_id
    where j.job_id = p_job_id and m.user_id = auth.uid()
      and (
        m.role = 'hrManager'
        or (
          m.role = 'hrReviewer'
          and p_permission = any(m.permissions)
          and exists (
            select 1 from public.job_assignments a
            where a.organization_id = m.organization_id
              and a.job_id = j.job_id
              and a.user_id = m.user_id
          )
        )
      )
  );
$$;
revoke all on function public.has_job_permission(text, text) from public, anon, authenticated;
grant execute on function public.has_job_permission(text, text) to authenticated;
revoke execute on function public.is_org_member(text, text[]) from anon;

drop policy jobs_hr_write on public.jobs;
alter policy jobs_read_published on public.jobs using (
  status = 'published'
  or public.has_job_permission(job_id, 'jobs:read')
  or public.has_job_permission(job_id, 'jobs:write')
  or public.has_job_permission(job_id, 'applications:review')
);

alter policy applications_select_scoped on public.applications using (
  candidate_id = auth.uid() or public.has_job_permission(job_id, 'applications:review')
);

alter policy cv_insights_hr_only on public.cv_insights using (
  exists (
    select 1 from public.applications a
    where a.application_id = cv_insights.application_id
      and public.has_job_permission(a.job_id, 'applications:review')
  )
);

alter policy decisions_hr_only on public.recruitment_decisions using (
  exists (
    select 1 from public.applications a
    where a.application_id = recruitment_decisions.application_id
      and public.has_job_permission(a.job_id, 'applications:review')
  )
);

-- The application RLS policy is intentionally independent of result
-- permissions. Resolve the job in a narrowly scoped helper so an assigned
-- results reviewer does not also need access to the application contents.
create function public.can_read_application_results(p_application_id text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.applications a
    where a.application_id = p_application_id
      and public.has_job_permission(a.job_id, 'results:read')
  );
$$;
revoke all on function public.can_read_application_results(text) from public, anon, authenticated;
grant execute on function public.can_read_application_results(text) to authenticated;

alter policy results_select_scoped on public.exam_results using (
  (candidate_id = auth.uid() and publication_status = 'released')
  or public.can_read_application_results(application_id)
);

-- Exact lookup used by the public Edge Function. Only this projection can be
-- returned and the base table remains unavailable to the anonymous role.
create function public.lookup_published_job(p_job_id text)
returns jsonb
language sql
stable
security invoker
set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'job_id', j.job_id,
    'title', j.title,
    'description', j.description,
    'category', j.category,
    'requirements', j.requirements,
    'application_deadline_utc', j.application_deadline_utc,
    'status', j.status,
    'version', j.version
  )
  from public.jobs j
  where j.job_id = p_job_id
    and j.status = 'published'
    and j.application_deadline_utc > pg_catalog.now();
$$;
revoke all on function public.lookup_published_job(text) from public, anon, authenticated;
grant execute on function public.lookup_published_job(text) to service_role;

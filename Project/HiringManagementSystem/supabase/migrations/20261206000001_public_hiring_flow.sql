-- Public hiring flow (decisions D019-D023 in workflow.md):
--   * HR self-registration creates a new company with the caller as HR Manager.
--   * Anyone can browse published jobs and apply without an account.
--   * HR shortlists after a human CV review and invites shortlisted applicants
--     to an exam. The invite-candidates Edge Function creates the candidate
--     account with a temporary password valid for three sign-ins.
--   * The server owns exam timing, answer acceptance and grading.

-- ---------------------------------------------------------------------------
-- 1. Schema changes
-- ---------------------------------------------------------------------------
alter table public.org_memberships add column full_name text;

alter table public.applications
  alter column candidate_id drop not null,
  add column applicant_name text,
  add column applicant_email text,
  add column applicant_phone text,
  add column consent_at timestamptz,
  add column upload_token_hash text,
  add column created_at timestamptz not null default now();

alter table public.applications
  add constraint applications_identity_present
    check (candidate_id is not null or applicant_email is not null),
  add constraint applications_applicant_email_format
    check (applicant_email is null
      or (char_length(applicant_email) <= 254
        and applicant_email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'));

create unique index applications_job_applicant_email_unique
  on public.applications (job_id, lower(applicant_email))
  where applicant_email is not null;

-- Column-level read access: the upload token hash is never readable by clients.
revoke select on public.applications from authenticated;
grant select (application_id, job_id, job_version, candidate_id, cv_document_id,
  form_responses, status, clarification_prompt, submitted_at, updated_at, version,
  applicant_name, applicant_email, applicant_phone, consent_at, created_at)
  on public.applications to authenticated;

create table public.assessment_items (
  assessment_id text not null references public.assessments (assessment_id) on delete cascade,
  question_id text not null references public.assessment_question_keys (question_id) on delete restrict,
  position integer not null check (position between 1 and 200),
  primary key (assessment_id, question_id),
  unique (assessment_id, position)
);
alter table public.assessments add column created_by uuid references auth.users (id);
alter table public.assessments add column created_at timestamptz not null default now();

create table public.candidate_credentials (
  user_id uuid primary key references auth.users (id) on delete cascade,
  logins_allowed integer not null default 3 check (logins_allowed between 1 and 10),
  issued_at timestamptz not null default now(),
  expires_at timestamptz not null,
  revoked_at timestamptz
);

create table public.candidate_logins (
  user_id uuid not null references auth.users (id) on delete cascade,
  session_id uuid not null,
  created_at timestamptz not null default now(),
  primary key (user_id, session_id)
);

create table public.email_outbox (
  outbox_id text primary key,
  application_id text references public.applications (application_id) on delete set null,
  invitation_id text references public.exam_invitations (invitation_id) on delete set null,
  recipient_email text not null,
  subject text not null,
  body_redacted text not null,
  delivery_state text not null default 'queued'
    check (delivery_state in ('queued', 'sent', 'failed', 'notConfigured')),
  provider_message_id text,
  last_error text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.assessment_items enable row level security;
alter table public.candidate_credentials enable row level security;
alter table public.candidate_logins enable row level security;
alter table public.email_outbox enable row level security;
revoke all on public.assessment_items, public.candidate_credentials,
  public.candidate_logins, public.email_outbox from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Internal helpers (not callable by clients)
-- ---------------------------------------------------------------------------
create function public.new_id(p_prefix text)
returns text
language sql
volatile
set search_path = ''
as $$
  select p_prefix || '_' || pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', '');
$$;
revoke all on function public.new_id(text) from public, anon, authenticated;

create function public.sha256_hex(p_value text)
returns text
language sql
immutable
set search_path = ''
as $$
  select pg_catalog.encode(pg_catalog.sha256(pg_catalog.convert_to(p_value, 'UTF8')), 'hex');
$$;
revoke all on function public.sha256_hex(text) from public, anon, authenticated;

create function public.write_audit(p_action text, p_target_type text, p_target_id text,
  p_actor uuid, p_previous text, p_new text, p_correlation text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.audit_events (audit_id, action, target_type, target_id, actor_id,
    previous_state, new_state, correlation_id)
  values (public.new_id('aud'), p_action, p_target_type, p_target_id,
    coalesce(p_actor, '00000000-0000-0000-0000-000000000000'::uuid),
    p_previous, p_new, coalesce(p_correlation, public.new_id('corr')));
$$;
revoke all on function public.write_audit(text, text, text, uuid, text, text, text)
  from public, anon, authenticated;

-- Same rule as has_job_permission, for a named actor (service-role callers).
create function public.actor_has_job_permission(p_actor uuid, p_job_id text, p_permission text)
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
    where j.job_id = p_job_id and m.user_id = p_actor
      and (m.role = 'hrManager'
        or (m.role = 'hrReviewer' and p_permission = any(m.permissions)
          and exists (select 1 from public.job_assignments a
            where a.organization_id = m.organization_id
              and a.job_id = j.job_id and a.user_id = m.user_id)))
  );
$$;
revoke all on function public.actor_has_job_permission(uuid, text, text)
  from public, anon, authenticated;

create function public.notify_user(p_recipient uuid, p_type text, p_title text,
  p_message text, p_related text, p_dedup text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  insert into public.notifications (notification_id, recipient_id, type, title, message,
    related_id, delivery_state, dedup_key)
  values (public.new_id('ntf'), p_recipient, p_type, p_title, p_message, p_related,
    'delivered', p_dedup)
  on conflict (dedup_key) do nothing;
$$;
revoke all on function public.notify_user(uuid, text, text, text, text, text)
  from public, anon, authenticated;

-- A candidate session is usable only after register_candidate_login accepted it.
create function public.candidate_session_ok()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.candidate_credentials c
    join public.candidate_logins l on l.user_id = c.user_id
    where c.user_id = auth.uid()
      and c.revoked_at is null
      and c.expires_at > pg_catalog.now()
      and l.session_id = nullif(auth.jwt() ->> 'session_id', '')::uuid
      and l.created_at >= c.issued_at
  );
$$;
revoke all on function public.candidate_session_ok() from public, anon, authenticated;

-- Grades an attempt from the answers accepted before its deadline.
create function public.finalize_attempt(p_attempt_id text, p_final_state text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  attempt public.exam_attempts;
  invitation public.exam_invitations;
  pass integer;
  earned integer := 0;
  maximum integer := 0;
  correct integer := 0;
  wrong integer := 0;
  unanswered integer := 0;
  item record;
  chosen text;
begin
  select * into attempt from public.exam_attempts where attempt_id = p_attempt_id for update;
  if not found or attempt.state not in ('inProgress', 'submitting') then
    return;
  end if;
  select * into invitation from public.exam_invitations where invitation_id = attempt.invitation_id;
  select a.pass_percent into pass from public.assessments a where a.assessment_id = attempt.assessment_id;

  for item in
    select k.question_id, k.correct_option_id, k.points_units
    from public.assessment_items i
    join public.assessment_question_keys k on k.question_id = i.question_id
    where i.assessment_id = attempt.assessment_id
  loop
    maximum := maximum + item.points_units;
    chosen := attempt.accepted_answers ->> item.question_id;
    if chosen is null then
      unanswered := unanswered + 1;
    elsif chosen = item.correct_option_id then
      correct := correct + 1;
      earned := earned + item.points_units;
    else
      wrong := wrong + 1;
    end if;
  end loop;

  update public.exam_attempts
  set state = p_final_state, submitted_at_utc = pg_catalog.now(), revision = revision + 1
  where attempt_id = p_attempt_id;

  insert into public.exam_results (attempt_id, application_id, candidate_id, assessment_id,
    assessment_version, raw_units, earned_units, max_units, pass_percent, correct_count,
    wrong_count, unanswered_count, passed, publication_status)
  values (attempt.attempt_id, invitation.application_id, attempt.candidate_id,
    attempt.assessment_id, attempt.assessment_version, earned, earned, greatest(maximum, 1),
    pass, correct, wrong, unanswered,
    maximum > 0 and earned * 100 >= pass * maximum, 'withheld')
  on conflict (attempt_id) do nothing;

  update public.exam_invitations set status = 'completed'
  where invitation_id = attempt.invitation_id;
  update public.applications
  set status = 'examCompleted', version = version + 1, updated_at = pg_catalog.now()
  where application_id = invitation.application_id
    and status in ('examInvited', 'examInProgress');

  perform public.notify_user(attempt.candidate_id, 'examSubmitted', 'Exam submitted',
    'Your answers were received. The recruiter will share results when they are ready.',
    invitation.application_id, 'exam-submitted:' || attempt.attempt_id);
  perform public.write_audit('submitExam', 'attempt', attempt.attempt_id,
    attempt.candidate_id, attempt.state, p_final_state, null);
end;
$$;
revoke all on function public.finalize_attempt(text, text) from public, anon, authenticated;

create function public.finalize_expired_attempts(p_job_id text default null)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  expired record;
begin
  for expired in
    select t.attempt_id
    from public.exam_attempts t
    join public.exam_invitations i on i.invitation_id = t.invitation_id
    join public.applications a on a.application_id = i.application_id
    where t.state = 'inProgress'
      and t.exam_deadline_utc < pg_catalog.now()
      and (p_job_id is null or a.job_id = p_job_id)
  loop
    perform public.finalize_attempt(expired.attempt_id, 'expired');
  end loop;
end;
$$;
revoke all on function public.finalize_expired_attempts(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. HR company registration
-- ---------------------------------------------------------------------------
create function public.register_company(p_company_name text, p_full_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  existing record;
  org text;
  company text := pg_catalog.btrim(p_company_name);
  person text := pg_catalog.btrim(p_full_name);
begin
  if actor is null then
    raise sqlstate '42501' using message = 'Sign in before registering a company.';
  end if;
  if exists (select 1 from auth.users u where u.id = actor
      and u.raw_app_meta_data ->> 'account_type' = 'candidate') then
    raise sqlstate '42501' using message = 'Candidate exam accounts cannot register a company.';
  end if;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('register_company:' || actor::text));
  select m.organization_id, o.name into existing
  from public.org_memberships m
  join public.organizations o on o.organization_id = m.organization_id
  where m.user_id = actor
  limit 1;
  if found then
    return pg_catalog.jsonb_build_object('organization_id', existing.organization_id,
      'name', existing.name);
  end if;

  if company is null or pg_catalog.char_length(company) not between 2 and 100
     or person is null or pg_catalog.char_length(person) not between 2 and 100 then
    raise sqlstate '22023' using message = 'Enter your full name and company name (2-100 characters).';
  end if;

  org := public.new_id('org');
  insert into public.organizations (organization_id, name) values (org, company);
  insert into public.org_memberships (organization_id, user_id, role, permissions, full_name)
  values (org, actor, 'hrManager',
    array['jobs:read', 'jobs:write', 'applications:review', 'results:read'], person);
  perform public.write_audit('registerCompany', 'organization', org, actor, null, 'active', null);
  return pg_catalog.jsonb_build_object('organization_id', org, 'name', company);
end;
$$;
revoke all on function public.register_company(text, text) from public, anon, authenticated;
grant execute on function public.register_company(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Public job board and applications without an account
-- ---------------------------------------------------------------------------
create function public.list_public_jobs(p_offset integer default 0)
returns table (job_id text, title text, description text, category text,
  requirements jsonb, form_fields jsonb, instructions text,
  application_deadline_utc timestamptz, organization_name text, version integer)
language sql
stable
security definer
set search_path = ''
as $$
  select j.job_id, j.title, j.description, j.category,
    coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object('label', r.value ->> 'label', 'type', r.value ->> 'type')
        order by r.position)
      from pg_catalog.jsonb_array_elements(
        case pg_catalog.jsonb_typeof(j.requirements) when 'array' then j.requirements
        else '[]'::jsonb end) with ordinality r(value, position)
      where pg_catalog.jsonb_typeof(r.value -> 'label') = 'string'
    ), '[]'::jsonb),
    case pg_catalog.jsonb_typeof(j.form_fields) when 'array' then j.form_fields
      else '[]'::jsonb end,
    j.instructions, j.application_deadline_utc, o.name, j.version
  from public.jobs j
  join public.organizations o on o.organization_id = j.organization_id
  where j.status = 'published' and j.application_deadline_utc > pg_catalog.now()
  order by j.updated_at desc, j.job_id
  limit 25 offset greatest(coalesce(p_offset, 0), 0);
$$;
revoke all on function public.list_public_jobs(integer) from public, anon, authenticated;
grant execute on function public.list_public_jobs(integer) to anon, authenticated;

create function public.submit_public_application(p_job_id text, p_full_name text,
  p_email text, p_phone text, p_form_responses jsonb, p_consent boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  job public.jobs;
  email text := pg_catalog.lower(pg_catalog.btrim(p_email));
  person text := pg_catalog.btrim(p_full_name);
  phone text := nullif(pg_catalog.btrim(p_phone), '');
  responses jsonb := coalesce(p_form_responses, '{}'::jsonb);
  existing public.applications;
  field jsonb;
  answer jsonb;
  app_id text;
  token text := pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', '')
    || pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', '');
  recent integer;
begin
  if p_consent is not true then
    raise sqlstate '22023' using message = 'Agree to the data notice to apply.';
  end if;
  if person is null or pg_catalog.char_length(person) not between 2 and 100 then
    raise sqlstate '22023' using message = 'Enter your full name.';
  end if;
  if email is null or pg_catalog.char_length(email) > 254
     or email !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
    raise sqlstate '22023' using message = 'Enter a valid email address.';
  end if;
  if phone is not null and phone !~ '^[0-9+() -]{6,30}$' then
    raise sqlstate '22023' using message = 'Enter a valid phone number.';
  end if;
  if pg_catalog.jsonb_typeof(responses) <> 'object'
     or pg_catalog.octet_length(responses::text) > 20000 then
    raise sqlstate '22023' using message = 'Check your answers.';
  end if;

  select * into job from public.jobs j
  where j.job_id = p_job_id and j.status = 'published'
    and j.application_deadline_utc > pg_catalog.now();
  if not found then
    raise sqlstate 'PT404' using message = 'This job is no longer accepting applications.';
  end if;

  for field in select value from pg_catalog.jsonb_array_elements(
      case pg_catalog.jsonb_typeof(job.form_fields) when 'array' then job.form_fields
      else '[]'::jsonb end)
  loop
    answer := responses -> (field ->> 'fieldId');
    if (field ->> 'required')::boolean is true and (answer is null
        or (pg_catalog.jsonb_typeof(answer) = 'string'
          and pg_catalog.btrim(answer #>> '{}') = '')) then
      raise sqlstate '22023' using message = 'Answer all required questions.';
    end if;
    if answer is not null and field ->> 'type' = 'singleSelect'
       and pg_catalog.jsonb_typeof(answer) = 'string' and pg_catalog.btrim(answer #>> '{}') <> ''
       and not (field -> 'options' ? (answer #>> '{}')) then
      raise sqlstate '22023' using message = 'Choose one of the listed options.';
    end if;
  end loop;

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('apply:' || email));
  select pg_catalog.count(*) into recent from public.applications a
  where pg_catalog.lower(a.applicant_email) = email
    and a.created_at > pg_catalog.now() - interval '1 hour';
  if recent >= 5 then
    raise sqlstate 'PT429' using message = 'Too many applications from this email. Try again later.';
  end if;

  select * into existing from public.applications a
  where a.job_id = p_job_id and pg_catalog.lower(a.applicant_email) = email
  for update;
  if found then
    if existing.status <> 'draft' then
      raise sqlstate 'PT409' using message = 'You have already applied for this job with this email.';
    end if;
    -- Restart an unfinished application with a fresh upload token.
    update public.applications set applicant_name = person, applicant_phone = phone,
      form_responses = responses, consent_at = pg_catalog.now(),
      upload_token_hash = public.sha256_hex(token), updated_at = pg_catalog.now()
    where application_id = existing.application_id;
    app_id := existing.application_id;
  else
    app_id := public.new_id('app');
    insert into public.applications (application_id, job_id, job_version, candidate_id,
      form_responses, status, applicant_name, applicant_email, applicant_phone,
      consent_at, upload_token_hash)
    values (app_id, job.job_id, job.version, null, responses, 'draft', person, email,
      phone, pg_catalog.now(), public.sha256_hex(token));
  end if;

  return pg_catalog.jsonb_build_object('application_id', app_id,
    'upload_path', 'applications/' || app_id || '/' || token || '.pdf');
end;
$$;
revoke all on function public.submit_public_application(text, text, text, text, jsonb, boolean)
  from public, anon, authenticated;
grant execute on function public.submit_public_application(text, text, text, text, jsonb, boolean)
  to anon, authenticated;

-- Storage policy helper: only the holder of an application's upload token can
-- create its single CV object, and only while the application is unfinished.
create function public.can_upload_application_cv(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_name ~ '^applications/app_[0-9a-f]{32}/[0-9a-f]{64}\.pdf$'
    and exists (
      select 1 from public.applications a
      where a.application_id = pg_catalog.split_part(p_name, '/', 2)
        and a.status = 'draft'
        and a.upload_token_hash = public.sha256_hex(
          pg_catalog.split_part(pg_catalog.split_part(p_name, '/', 3), '.', 1))
    );
$$;
revoke all on function public.can_upload_application_cv(text) from public, anon, authenticated;
grant execute on function public.can_upload_application_cv(text) to anon, authenticated;

create function public.can_review_application_cv(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1 from public.applications a
    where a.application_id = pg_catalog.split_part(p_name, '/', 2)
      and public.has_job_permission(a.job_id, 'applications:review')
  );
$$;
revoke all on function public.can_review_application_cv(text) from public, anon, authenticated;
grant execute on function public.can_review_application_cv(text) to authenticated;

create policy cv_upload_with_application_token on storage.objects
  for insert to anon, authenticated
  with check (bucket_id = 'cv-documents' and public.can_upload_application_cv(name));

create policy cv_read_by_reviewers on storage.objects
  for select to authenticated
  using (bucket_id = 'cv-documents' and public.can_review_application_cv(name));

create function public.finalize_public_application(p_application_id text,
  p_upload_path text, p_file_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  app public.applications;
  object_meta jsonb;
  document text := public.new_id('cv');
  file_name text := pg_catalog.left(pg_catalog.regexp_replace(
    coalesce(pg_catalog.btrim(p_file_name), ''), '[/\\[:cntrl:]]', '_', 'g'), 200);
  token text := pg_catalog.split_part(pg_catalog.split_part(p_upload_path, '/', 3), '.', 1);
begin
  select * into app from public.applications a
  where a.application_id = p_application_id for update;
  if not found or app.status <> 'draft'
     or p_upload_path is distinct from ('applications/' || p_application_id || '/' || token || '.pdf')
     or app.upload_token_hash is distinct from public.sha256_hex(token) then
    raise sqlstate 'PT404' using message = 'This application could not be completed. Start again.';
  end if;

  select o.metadata into object_meta from storage.objects o
  where o.bucket_id = 'cv-documents' and o.name = p_upload_path;
  if not found then
    raise sqlstate '22023' using message = 'Upload your CV before submitting.';
  end if;
  if coalesce(object_meta ->> 'mimetype', '') <> 'application/pdf'
     or coalesce((object_meta ->> 'size')::bigint, 0) not between 1 and 10485760 then
    raise sqlstate '22023' using message = 'Your CV must be a PDF of 10 MB or less.';
  end if;

  insert into public.cv_documents (document_id, application_id, storage_object_path, filename,
    mime_type, size_bytes, sha256, upload_state, processing_state)
  values (document, app.application_id, p_upload_path,
    case when file_name = '' then 'cv.pdf' else file_name end, 'application/pdf',
    (object_meta ->> 'size')::integer, coalesce(object_meta ->> 'eTag', ''), 'uploaded', 'pending');

  update public.applications set status = 'submitted', cv_document_id = document,
    submitted_at = pg_catalog.now(), upload_token_hash = null, version = version + 1,
    updated_at = pg_catalog.now()
  where application_id = app.application_id;
  perform public.write_audit('submitApplication', 'application', app.application_id, null,
    'draft', 'submitted', null);
  return pg_catalog.jsonb_build_object('application_id', app.application_id,
    'status', 'submitted');
end;
$$;
revoke all on function public.finalize_public_application(text, text, text)
  from public, anon, authenticated;
grant execute on function public.finalize_public_application(text, text, text)
  to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. HR portal: applicants, decisions, assessments, results
-- ---------------------------------------------------------------------------
create function public.list_job_applicants(p_job_id text, p_offset integer default 0)
returns table (application_id text, status text, version integer, applicant_name text,
  applicant_email text, applicant_phone text, form_responses jsonb, submitted_at timestamptz,
  cv_path text, cv_file_name text, cv_size_bytes integer, invitation_status text,
  invitation_closes_at timestamptz, email_state text, attempt_state text,
  earned_units integer, max_units integer, passed boolean, publication_status text)
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not public.has_job_permission(p_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this job.';
  end if;
  perform public.finalize_expired_attempts(p_job_id);
  return query
  select a.application_id, a.status, a.version, a.applicant_name, a.applicant_email,
    a.applicant_phone, a.form_responses, a.submitted_at,
    d.storage_object_path, d.filename, d.size_bytes,
    inv.status, inv.closes_at_utc, mail.delivery_state, t.state,
    r.earned_units, r.max_units, r.passed, r.publication_status
  from public.applications a
  left join public.cv_documents d on d.document_id = a.cv_document_id
  left join lateral (
    select i.* from public.exam_invitations i
    where i.application_id = a.application_id and i.status <> 'revoked'
    order by i.opens_at_utc desc limit 1
  ) inv on true
  left join lateral (
    select e.delivery_state from public.email_outbox e
    where e.invitation_id = inv.invitation_id
    order by e.created_at desc limit 1
  ) mail on true
  left join lateral (
    select x.* from public.exam_attempts x
    where x.invitation_id = inv.invitation_id
    order by x.started_at_utc desc nulls last limit 1
  ) t on true
  left join public.exam_results r on r.attempt_id = t.attempt_id
  where a.job_id = p_job_id and a.status <> 'draft'
  order by a.submitted_at desc nulls last, a.application_id
  limit 100 offset greatest(coalesce(p_offset, 0), 0);
end;
$$;
revoke all on function public.list_job_applicants(text, integer) from public, anon, authenticated;
grant execute on function public.list_job_applicants(text, integer) to authenticated;

create function public.decide_application(p_application_id text, p_action text,
  p_expected_version integer, p_note text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  app public.applications;
  target text;
begin
  if p_action not in ('shortlist', 'reject') then
    raise sqlstate '22023' using message = 'Unknown decision.';
  end if;
  select * into app from public.applications a
  where a.application_id = p_application_id for update;
  if not found or not public.has_job_permission(app.job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this application.';
  end if;
  target := case p_action when 'shortlist' then 'approved' else 'declined' end;
  if app.status = target then
    return pg_catalog.jsonb_build_object('application_id', app.application_id,
      'status', app.status, 'version', app.version);
  end if;
  if p_expected_version is distinct from app.version then
    raise sqlstate 'PT409' using message = 'This application changed. Refresh and try again.';
  end if;
  if not ((p_action = 'shortlist' and app.status in ('submitted', 'pendingReview'))
       or (p_action = 'reject' and app.status in ('submitted', 'pendingReview', 'approved'))) then
    raise sqlstate 'PT409' using message = 'This decision is not available at the current stage.';
  end if;

  update public.applications set status = target, version = version + 1,
    updated_at = pg_catalog.now()
  where application_id = app.application_id;
  insert into public.recruitment_decisions (decision_id, application_id, actor_id, action,
    reason_code, private_note)
  values (public.new_id('dec'), app.application_id, actor,
    case p_action when 'shortlist' then 'approve' else 'decline' end, 'hrCvReview',
    nullif(pg_catalog.left(pg_catalog.btrim(p_note), 2000), ''));
  perform public.write_audit(p_action, 'application', app.application_id, actor, app.status,
    target, null);
  return pg_catalog.jsonb_build_object('application_id', app.application_id,
    'status', target, 'version', app.version + 1);
end;
$$;
revoke all on function public.decide_application(text, text, integer, text)
  from public, anon, authenticated;
grant execute on function public.decide_application(text, text, integer, text) to authenticated;

create function public.create_assessment(p_job_id text, p_title text, p_instructions text,
  p_duration_minutes integer, p_pass_percent integer, p_questions jsonb, p_request_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  job public.jobs;
  assessment text;
  question jsonb;
  question_id text;
  options jsonb;
  item_position integer := 0;
  heading text := pg_catalog.btrim(p_title);
begin
  if p_request_id is null or p_request_id !~ '^[A-Za-z0-9_-]{3,80}$' then
    raise sqlstate '22023' using message = 'Invalid request.';
  end if;
  select * into job from public.jobs j where j.job_id = p_job_id;
  if not found or not exists (
      select 1 from public.org_memberships m
      where m.user_id = actor and m.organization_id = job.organization_id
        and m.role = 'hrManager') then
    raise sqlstate '42501' using message = 'Only the company HR manager can create exams.';
  end if;
  assessment := 'asm_' || p_request_id;
  if exists (select 1 from public.assessments a where a.assessment_id = assessment) then
    return pg_catalog.jsonb_build_object('assessment_id', assessment);
  end if;
  if heading is null or pg_catalog.char_length(heading) not between 3 and 120
     or p_duration_minutes is null or p_duration_minutes not between 5 and 120
     or p_pass_percent is null or p_pass_percent not between 0 and 100
     or pg_catalog.jsonb_typeof(p_questions) is distinct from 'array'
     or pg_catalog.jsonb_array_length(p_questions) not between 1 and 100
     or pg_catalog.char_length(coalesce(p_instructions, '')) > 5000 then
    raise sqlstate '22023' using message = 'Check the title, duration (5-120 minutes), pass mark and questions.';
  end if;

  insert into public.assessments (assessment_id, job_id, version, title, instructions, mode,
    published_state, duration_ms, per_question_timer_enabled, pass_percent,
    proctoring_policy_id, created_by)
  values (assessment, job.job_id, 1, heading, coalesce(pg_catalog.btrim(p_instructions), ''),
    job.category, 'published', p_duration_minutes * 60000, false, p_pass_percent,
    'standard-v1', actor);

  for question in select value from pg_catalog.jsonb_array_elements(p_questions)
  loop
    item_position := item_position + 1;
    if pg_catalog.jsonb_typeof(question -> 'options') is distinct from 'array'
       or pg_catalog.jsonb_array_length(question -> 'options') not between 2 and 6
       or pg_catalog.char_length(pg_catalog.btrim(coalesce(question ->> 'prompt', ''))) not between 3 and 2000
       or coalesce(question ->> 'correct_index', '') !~ '^[0-9]$'
       or (question ->> 'correct_index')::integer >= pg_catalog.jsonb_array_length(question -> 'options')
       or coalesce(question ->> 'points', '1') !~ '^[0-9]{1,3}$'
       or coalesce((question ->> 'points')::integer, 1) not between 1 and 100
       or exists (select 1 from pg_catalog.jsonb_array_elements(question -> 'options') o
         where pg_catalog.jsonb_typeof(o) <> 'string'
           or pg_catalog.char_length(pg_catalog.btrim(o #>> '{}')) not between 1 and 500) then
      raise sqlstate '22023' using message = 'Question ' || item_position
        || ' needs a prompt, 2-6 filled options and one correct answer.';
    end if;
    select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'id', 'o' || o.idx, 'text', pg_catalog.btrim(o.value #>> '{}')) order by o.idx)
      into options
    from pg_catalog.jsonb_array_elements(question -> 'options') with ordinality o(value, idx);
    question_id := public.new_id('q');
    insert into public.assessment_question_keys (question_id, organization_id, category, section,
      difficulty, prompt, options, correct_option_id, points_units)
    values (question_id, job.organization_id, job.category, 'General', 'medium',
      pg_catalog.btrim(question ->> 'prompt'), options,
      'o' || ((question ->> 'correct_index')::integer + 1),
      coalesce((question ->> 'points')::integer, 1));
    insert into public.assessment_items (assessment_id, question_id, position)
    values (assessment, question_id, item_position);
  end loop;

  perform public.write_audit('createAssessment', 'assessment', assessment, actor, null,
    'published', p_request_id);
  return pg_catalog.jsonb_build_object('assessment_id', assessment);
end;
$$;
revoke all on function public.create_assessment(text, text, text, integer, integer, jsonb, text)
  from public, anon, authenticated;
grant execute on function public.create_assessment(text, text, text, integer, integer, jsonb, text)
  to authenticated;

create function public.list_job_assessments(p_job_id text)
returns table (assessment_id text, title text, instructions text, duration_minutes integer,
  pass_percent integer, question_count integer, total_points integer, created_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not public.has_job_permission(p_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this job.';
  end if;
  return query
  select a.assessment_id, a.title, a.instructions, a.duration_ms / 60000, a.pass_percent,
    (select pg_catalog.count(*)::integer from public.assessment_items i
      where i.assessment_id = a.assessment_id),
    (select coalesce(pg_catalog.sum(k.points_units), 0)::integer
      from public.assessment_items i
      join public.assessment_question_keys k on k.question_id = i.question_id
      where i.assessment_id = a.assessment_id),
    a.created_at
  from public.assessments a
  where a.job_id = p_job_id and a.published_state = 'published'
  order by a.created_at desc;
end;
$$;
revoke all on function public.list_job_assessments(text) from public, anon, authenticated;
grant execute on function public.list_job_assessments(text) to authenticated;

create function public.release_results(p_application_ids text[])
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  released integer := 0;
  rec record;
begin
  if p_application_ids is null or pg_catalog.cardinality(p_application_ids) not between 1 and 100 then
    raise sqlstate '22023' using message = 'Select between 1 and 100 applicants.';
  end if;
  for rec in
    select r.attempt_id, r.candidate_id, a.application_id, a.job_id, a.status
    from public.exam_results r
    join public.applications a on a.application_id = r.application_id
    where r.application_id = any(p_application_ids) and r.publication_status = 'withheld'
    for update of r
  loop
    if not public.has_job_permission(rec.job_id, 'results:read') then
      raise sqlstate '42501' using message = 'You do not have access to these results.';
    end if;
    update public.exam_results set publication_status = 'released',
      released_at_utc = pg_catalog.now()
    where attempt_id = rec.attempt_id;
    update public.applications set status = 'resultsReady', version = version + 1,
      updated_at = pg_catalog.now()
    where application_id = rec.application_id and status = 'examCompleted';
    perform public.notify_user(rec.candidate_id, 'resultsReleased', 'Exam result available',
      'Your exam result is available in the app.', rec.application_id,
      'results-released:' || rec.attempt_id);
    perform public.write_audit('releaseResult', 'attempt', rec.attempt_id, actor, 'withheld',
      'released', null);
    released := released + 1;
  end loop;
  return released;
end;
$$;
revoke all on function public.release_results(text[]) from public, anon, authenticated;
grant execute on function public.release_results(text[]) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Exam invitations (called by the invite-candidates Edge Function)
-- ---------------------------------------------------------------------------
-- Runs as the inviting HR user, so authorization uses their JWT.
create function public.authorize_exam_invitations(p_application_ids text[], p_assessment_id text)
returns table (application_id text, ok boolean, reason text, applicant_email text,
  applicant_name text, candidate_id uuid, job_title text, organization_name text,
  assessment_title text, duration_minutes integer)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  assessment public.assessments;
begin
  if actor is null then
    raise sqlstate '42501' using message = 'Sign in again to continue.';
  end if;
  if p_application_ids is null or pg_catalog.cardinality(p_application_ids) not between 1 and 50 then
    raise sqlstate '22023' using message = 'Select between 1 and 50 applicants.';
  end if;
  select * into assessment from public.assessments a
  where a.assessment_id = p_assessment_id and a.published_state = 'published';
  if not found then
    raise sqlstate 'PT404' using message = 'Choose a published exam.';
  end if;

  return query
  select ids.id,
    (a.application_id is not null
      and public.has_job_permission(a.job_id, 'applications:review')
      and a.job_id = assessment.job_id
      and a.status in ('approved', 'examInvited')
      and not exists (select 1 from public.exam_attempts x
        join public.exam_invitations i on i.invitation_id = x.invitation_id
        where i.application_id = a.application_id)),
    case
      when a.application_id is null or not public.has_job_permission(a.job_id, 'applications:review')
        then 'Application not found.'
      when a.job_id <> assessment.job_id then 'The exam belongs to a different job.'
      when exists (select 1 from public.exam_attempts x
        join public.exam_invitations i on i.invitation_id = x.invitation_id
        where i.application_id = a.application_id) then 'The candidate already started the exam.'
      when a.status not in ('approved', 'examInvited') then 'Shortlist the applicant first.'
      else null
    end,
    a.applicant_email, a.applicant_name, a.candidate_id, j.title, o.name, assessment.title,
    assessment.duration_ms / 60000
  from pg_catalog.unnest(p_application_ids) as ids(id)
  left join public.applications a on a.application_id = ids.id
  left join public.jobs j on j.job_id = a.job_id
  left join public.organizations o on o.organization_id = j.organization_id;
end;
$$;
revoke all on function public.authorize_exam_invitations(text[], text) from public, anon, authenticated;
grant execute on function public.authorize_exam_invitations(text[], text) to authenticated;

create function public.find_account_by_email(p_email text)
returns table (user_id uuid, account_type text, is_hr boolean)
language sql
stable
security definer
set search_path = ''
as $$
  select u.id, coalesce(u.raw_app_meta_data ->> 'account_type', ''),
    exists (select 1 from public.org_memberships m where m.user_id = u.id)
  from auth.users u
  where pg_catalog.lower(u.email) = pg_catalog.lower(pg_catalog.btrim(p_email))
  limit 1;
$$;
revoke all on function public.find_account_by_email(text) from public, anon, authenticated;
grant execute on function public.find_account_by_email(text) to service_role;

create function public.issue_exam_invitation(p_actor uuid, p_application_id text,
  p_candidate_id uuid, p_assessment_id text, p_closes_at timestamptz, p_subject text,
  p_body_redacted text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  app public.applications;
  assessment public.assessments;
  invitation text := public.new_id('inv');
  outbox text := public.new_id('mail');
  closes timestamptz := least(greatest(p_closes_at, pg_catalog.now() + interval '1 hour'),
    pg_catalog.now() + interval '30 days');
begin
  select * into app from public.applications a
  where a.application_id = p_application_id for update;
  select * into assessment from public.assessments s
  where s.assessment_id = p_assessment_id and s.published_state = 'published';
  if app.application_id is null or assessment.assessment_id is null
     or app.job_id <> assessment.job_id
     or not public.actor_has_job_permission(p_actor, app.job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this application.';
  end if;
  if app.status not in ('approved', 'examInvited') then
    raise sqlstate 'PT409' using message = 'Shortlist the applicant first.';
  end if;
  if app.candidate_id is not null and app.candidate_id <> p_candidate_id then
    raise sqlstate 'PT409' using message = 'This application belongs to a different account.';
  end if;
  if exists (select 1 from public.exam_attempts x
      join public.exam_invitations i on i.invitation_id = x.invitation_id
      where i.application_id = app.application_id) then
    raise sqlstate 'PT409' using message = 'The candidate already started the exam.';
  end if;

  update public.exam_invitations set status = 'revoked'
  where application_id = app.application_id and status in ('issued', 'active');
  insert into public.exam_invitations (invitation_id, application_id, candidate_id, assessment_id,
    assessment_version, opens_at_utc, closes_at_utc, allowed_attempts, status)
  values (invitation, app.application_id, p_candidate_id, assessment.assessment_id,
    assessment.version, pg_catalog.now(), closes, 1, 'issued');

  insert into public.candidate_credentials as c (user_id, logins_allowed, issued_at, expires_at, revoked_at)
  values (p_candidate_id, 3, pg_catalog.now(), closes + interval '7 days', null)
  on conflict (user_id) do update set logins_allowed = 3, issued_at = pg_catalog.now(),
    expires_at = greatest(excluded.expires_at, c.expires_at), revoked_at = null;

  update public.applications set candidate_id = p_candidate_id, status = 'examInvited',
    version = version + 1, updated_at = pg_catalog.now()
  where application_id = app.application_id;

  insert into public.email_outbox (outbox_id, application_id, invitation_id, recipient_email,
    subject, body_redacted)
  values (outbox, app.application_id, invitation, app.applicant_email,
    pg_catalog.left(p_subject, 200), pg_catalog.left(p_body_redacted, 10000));

  perform public.notify_user(p_candidate_id, 'examInvitation', 'Exam invitation',
    'You are invited to the exam "' || assessment.title || '". Open My exams to start before '
      || pg_catalog.to_char(closes at time zone 'UTC', 'YYYY-MM-DD HH24:MI') || ' UTC.',
    app.application_id, 'exam-invitation:' || invitation);
  perform public.write_audit('inviteToExam', 'application', app.application_id, p_actor,
    app.status, 'examInvited', invitation);
  return pg_catalog.jsonb_build_object('invitation_id', invitation, 'outbox_id', outbox,
    'closes_at', closes);
end;
$$;
revoke all on function public.issue_exam_invitation(uuid, text, uuid, text, timestamptz, text, text)
  from public, anon, authenticated;
grant execute on function public.issue_exam_invitation(uuid, text, uuid, text, timestamptz, text, text)
  to service_role;

create function public.record_email_delivery(p_outbox_id text, p_state text,
  p_provider_message_id text, p_error text)
returns void
language sql
volatile
security definer
set search_path = ''
as $$
  update public.email_outbox set delivery_state = p_state,
    provider_message_id = p_provider_message_id,
    last_error = pg_catalog.left(p_error, 500), updated_at = pg_catalog.now()
  where outbox_id = p_outbox_id;
$$;
revoke all on function public.record_email_delivery(text, text, text, text)
  from public, anon, authenticated;
grant execute on function public.record_email_delivery(text, text, text, text) to service_role;

-- ---------------------------------------------------------------------------
-- 7. Candidate sign-in limit and exam taking
-- ---------------------------------------------------------------------------
create function public.register_candidate_login()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  sid uuid := nullif(auth.jwt() ->> 'session_id', '')::uuid;
  credential public.candidate_credentials;
  used integer;
begin
  if actor is null or sid is null then
    raise sqlstate '42501' using message = 'Sign in again to continue.';
  end if;
  select * into credential from public.candidate_credentials c where c.user_id = actor for update;
  if not found or credential.revoked_at is not null then
    raise sqlstate 'PT403' using message = 'Your exam login is not active. Ask the recruiter to resend your invitation.';
  end if;
  select pg_catalog.count(*) into used from public.candidate_logins l
  where l.user_id = actor and l.created_at >= credential.issued_at;
  if exists (select 1 from public.candidate_logins l
      where l.user_id = actor and l.session_id = sid
        and l.created_at >= credential.issued_at) then
    return pg_catalog.jsonb_build_object('logins_used', used,
      'logins_allowed', credential.logins_allowed, 'expires_at', credential.expires_at);
  end if;
  if credential.expires_at <= pg_catalog.now() then
    raise sqlstate 'PT403' using message = 'Your temporary password has expired. Ask the recruiter to resend your invitation.';
  end if;
  if used >= credential.logins_allowed then
    raise sqlstate 'PT403' using message = 'This temporary password has already been used '
      || credential.logins_allowed || ' times. Ask the recruiter to resend your invitation.';
  end if;
  insert into public.candidate_logins (user_id, session_id) values (actor, sid)
  on conflict do nothing;
  return pg_catalog.jsonb_build_object('logins_used', used + 1,
    'logins_allowed', credential.logins_allowed, 'expires_at', credential.expires_at);
end;
$$;
revoke all on function public.register_candidate_login() from public, anon, authenticated;
grant execute on function public.register_candidate_login() to authenticated;

create function public.list_my_exams()
returns table (invitation_id text, application_id text, job_title text, organization_name text,
  assessment_title text, instructions text, duration_minutes integer, question_count integer,
  opens_at timestamptz, closes_at timestamptz, invitation_status text, attempt_id text,
  attempt_state text, deadline_at timestamptz, result_released boolean, earned_units integer,
  max_units integer, passed boolean)
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  perform public.finalize_attempt(t.attempt_id, 'expired')
  from public.exam_attempts t
  where t.candidate_id = auth.uid() and t.state = 'inProgress'
    and t.exam_deadline_utc < pg_catalog.now();

  return query
  select i.invitation_id, i.application_id, j.title, o.name, s.title, s.instructions,
    s.duration_ms / 60000,
    (select pg_catalog.count(*)::integer from public.assessment_items x
      where x.assessment_id = s.assessment_id),
    i.opens_at_utc, i.closes_at_utc, i.status, t.attempt_id, t.state, t.exam_deadline_utc,
    coalesce(r.publication_status = 'released', false),
    case when r.publication_status = 'released' then r.earned_units end,
    case when r.publication_status = 'released' then r.max_units end,
    case when r.publication_status = 'released' then r.passed end
  from public.exam_invitations i
  join public.applications a on a.application_id = i.application_id
  join public.jobs j on j.job_id = a.job_id
  join public.organizations o on o.organization_id = j.organization_id
  join public.assessments s on s.assessment_id = i.assessment_id
  left join public.exam_attempts t on t.invitation_id = i.invitation_id
  left join public.exam_results r on r.attempt_id = t.attempt_id
  where i.candidate_id = auth.uid() and i.status <> 'revoked'
  order by i.opens_at_utc desc;
end;
$$;
revoke all on function public.list_my_exams() from public, anon, authenticated;
grant execute on function public.list_my_exams() to authenticated;

create function public.start_exam(p_invitation_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  invitation public.exam_invitations;
  assessment public.assessments;
  attempt public.exam_attempts;
  question_order jsonb;
  questions jsonb;
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  select * into invitation from public.exam_invitations i
  where i.invitation_id = p_invitation_id and i.candidate_id = actor for update;
  if not found or invitation.status = 'revoked' then
    raise sqlstate 'PT404' using message = 'This exam invitation is not available.';
  end if;
  select * into assessment from public.assessments s where s.assessment_id = invitation.assessment_id;
  select * into attempt from public.exam_attempts t where t.invitation_id = invitation.invitation_id
  for update;

  if found then
    if attempt.state = 'inProgress' and attempt.exam_deadline_utc < pg_catalog.now() then
      perform public.finalize_attempt(attempt.attempt_id, 'expired');
      raise sqlstate 'PT409' using message = 'Time is up. Your saved answers were submitted.';
    end if;
    if attempt.state <> 'inProgress' then
      raise sqlstate 'PT409' using message = 'You have already completed this exam.';
    end if;
  else
    if pg_catalog.now() < invitation.opens_at_utc or pg_catalog.now() >= invitation.closes_at_utc then
      raise sqlstate 'PT409' using message = 'This exam is not open right now.';
    end if;
    select pg_catalog.jsonb_agg(i.question_id order by pg_catalog.random()) into question_order
    from public.assessment_items i where i.assessment_id = assessment.assessment_id;
    insert into public.exam_attempts (attempt_id, invitation_id, candidate_id, assessment_id,
      assessment_version, state, current_position, total_questions, exam_deadline_utc,
      pinned_order, accepted_answers, started_at_utc)
    values (public.new_id('att'), invitation.invitation_id, actor, assessment.assessment_id,
      assessment.version, 'inProgress', 1, pg_catalog.jsonb_array_length(question_order),
      least(pg_catalog.now() + pg_catalog.make_interval(secs => assessment.duration_ms / 1000.0),
        invitation.closes_at_utc),
      question_order, '{}'::jsonb, pg_catalog.now())
    returning * into attempt;
    update public.exam_invitations set status = 'active', used_attempts = used_attempts + 1
    where invitation_id = invitation.invitation_id;
    update public.applications set status = 'examInProgress', version = version + 1,
      updated_at = pg_catalog.now()
    where application_id = invitation.application_id and status = 'examInvited';
    perform public.write_audit('startExam', 'attempt', attempt.attempt_id, actor, null,
      'inProgress', null);
  end if;

  select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'question_id', k.question_id, 'prompt', k.prompt, 'points', k.points_units,
      'options', (select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'id', opt ->> 'id', 'text', opt ->> 'text'))
        from pg_catalog.jsonb_array_elements(k.options) opt))
    order by q.idx)
    into questions
  from pg_catalog.jsonb_array_elements_text(attempt.pinned_order) with ordinality q(id, idx)
  join public.assessment_question_keys k on k.question_id = q.id;

  return pg_catalog.jsonb_build_object('attempt_id', attempt.attempt_id,
    'title', assessment.title, 'deadline_at', attempt.exam_deadline_utc,
    'server_now', pg_catalog.now(), 'questions', coalesce(questions, '[]'::jsonb),
    'answers', attempt.accepted_answers);
end;
$$;
revoke all on function public.start_exam(text) from public, anon, authenticated;
grant execute on function public.start_exam(text) to authenticated;

create function public.save_exam_answer(p_attempt_id text, p_question_id text, p_option_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  attempt public.exam_attempts;
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  select * into attempt from public.exam_attempts t
  where t.attempt_id = p_attempt_id and t.candidate_id = auth.uid() for update;
  if not found or attempt.state <> 'inProgress' then
    raise sqlstate 'PT409' using message = 'This exam is no longer in progress.';
  end if;
  -- Five seconds of grace absorbs network latency for answers chosen in time.
  if pg_catalog.now() > attempt.exam_deadline_utc + interval '5 seconds' then
    perform public.finalize_attempt(attempt.attempt_id, 'expired');
    raise sqlstate 'PT409' using message = 'Time is up. Your saved answers were submitted.';
  end if;
  if not (attempt.pinned_order ? p_question_id) or not exists (
      select 1 from public.assessment_question_keys k,
        pg_catalog.jsonb_array_elements(k.options) opt
      where k.question_id = p_question_id and opt ->> 'id' = p_option_id) then
    raise sqlstate '22023' using message = 'Choose one of the listed answers.';
  end if;
  update public.exam_attempts
  set accepted_answers = accepted_answers || pg_catalog.jsonb_build_object(p_question_id, p_option_id),
    revision = revision + 1
  where attempt_id = attempt.attempt_id;
  return pg_catalog.jsonb_build_object('saved', true, 'server_now', pg_catalog.now());
end;
$$;
revoke all on function public.save_exam_answer(text, text, text) from public, anon, authenticated;
grant execute on function public.save_exam_answer(text, text, text) to authenticated;

create function public.submit_exam(p_attempt_id text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  attempt public.exam_attempts;
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  select * into attempt from public.exam_attempts t
  where t.attempt_id = p_attempt_id and t.candidate_id = auth.uid();
  if not found then
    raise sqlstate 'PT404' using message = 'This exam attempt is not available.';
  end if;
  if attempt.state = 'inProgress' then
    perform public.finalize_attempt(attempt.attempt_id,
      case when pg_catalog.now() > attempt.exam_deadline_utc + interval '5 seconds'
        then 'expired' else 'submitted' end);
  end if;
  select * into attempt from public.exam_attempts t where t.attempt_id = p_attempt_id;
  return pg_catalog.jsonb_build_object('attempt_id', attempt.attempt_id,
    'state', attempt.state, 'submitted_at', attempt.submitted_at_utc,
    'answered', (select pg_catalog.count(*) from pg_catalog.jsonb_object_keys(attempt.accepted_answers)),
    'total', attempt.total_questions);
end;
$$;
revoke all on function public.submit_exam(text) from public, anon, authenticated;
grant execute on function public.submit_exam(text) to authenticated;

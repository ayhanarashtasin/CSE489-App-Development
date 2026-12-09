-- HiringManagementSystem — Connected Mode Initial Schema & Default-Deny RLS
-- Version: 1.0 (Local/Staging only — review & test before any hosted deployment)
-- Matches architecture.md sections 4, 6, 7 and security-privacy.md.

create extension if not exists pgcrypto;

-- 1. Organizations & Server-Managed Memberships (never editable by client metadata)
create table if not exists public.organizations (
  organization_id text primary key,
  name text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.org_memberships (
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (role in ('hrReviewer', 'hrManager')),
  permissions text[] not null default '{}',
  created_at timestamptz not null default now(),
  primary key (organization_id, user_id)
);

-- Helper: fixed search_path invoker/security helper for organization membership checks.
create or replace function public.is_org_member(p_org_id text, p_roles text[] default array['hrReviewer','hrManager'])
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.org_memberships m
    where m.organization_id = p_org_id
      and m.user_id = auth.uid()
      and m.role = any(p_roles)
  );
$$;

revoke all on function public.is_org_member(text, text[]) from public;
grant execute on function public.is_org_member(text, text[]) to authenticated;

-- 2. Jobs
create table if not exists public.jobs (
  job_id text primary key,
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  title text not null check (char_length(trim(title)) between 3 and 100),
  description text not null,
  category text not null check (category in ('business', 'technical')),
  requirements jsonb not null default '[]'::jsonb,
  form_fields jsonb not null default '[]'::jsonb,
  instructions text,
  application_deadline_utc timestamptz not null,
  status text not null check (status in ('draft', 'published', 'closed')),
  version integer not null default 1 check (version >= 1),
  updated_at timestamptz not null default now()
);

-- 3. Applications (enforces one application per candidate per job atomically)
create table if not exists public.applications (
  application_id text primary key,
  job_id text not null references public.jobs(job_id) on delete restrict,
  job_version integer not null,
  candidate_id uuid not null references auth.users(id) on delete restrict,
  cv_document_id text,
  form_responses jsonb not null default '{}'::jsonb,
  status text not null check (status in (
    'draft','submitted','pendingReview','clarificationRequested','approved',
    'declined','examInvited','examInProgress','examCompleted','resultsReady',
    'interviewShortlisted','interviewInvited','interviewCompleted',
    'selected','notSelected','withdrawn'
  )),
  clarification_prompt text,
  submitted_at timestamptz,
  updated_at timestamptz not null default now(),
  version integer not null default 1 check (version >= 1),
  unique (job_id, candidate_id)
);

-- 4. CV Documents & Source-Linked Insights
create table if not exists public.cv_documents (
  document_id text primary key,
  application_id text not null references public.applications(application_id) on delete cascade,
  storage_object_path text not null,
  filename text not null,
  mime_type text not null check (mime_type = 'application/pdf'),
  size_bytes integer not null check (size_bytes > 0 and size_bytes <= 10485760),
  sha256 text not null,
  upload_state text not null check (upload_state in ('pending','uploaded','quarantined','failed')),
  processing_state text not null check (processing_state in ('pending','processing','ready','failed')),
  version integer not null default 1,
  page_count integer not null default 1 check (page_count >= 1),
  created_at timestamptz not null default now()
);

create table if not exists public.cv_insights (
  insight_id text primary key,
  application_id text not null references public.applications(application_id) on delete cascade,
  cv_version integer not null,
  requirement_findings jsonb not null default '[]'::jsonb,
  highlights jsonb not null default '[]'::jsonb,
  unknowns jsonb not null default '[]'::jsonb,
  model_version text,
  source text not null check (source in ('mock', 'remote')),
  generated_at timestamptz not null default now()
);

-- 5. HR Recruitment Decisions (private_note strictly restricted to HR table; candidate view omits it)
create table if not exists public.recruitment_decisions (
  decision_id text primary key,
  application_id text not null references public.applications(application_id) on delete cascade,
  actor_id uuid not null references auth.users(id),
  action text not null,
  reason_code text not null,
  reason_detail text,
  private_note text,
  candidate_message text,
  manual_original_cv_reviewed boolean not null default false,
  created_at timestamptz not null default now()
);

create or replace view public.candidate_visible_decisions as
select
  d.decision_id,
  d.application_id,
  d.action,
  d.reason_code,
  d.candidate_message,
  d.created_at
from public.recruitment_decisions d;

-- 6. Assessments, Immutable Snapshots & Locked Answer Keys (NEVER readable by candidates)
create table if not exists public.assessments (
  assessment_id text primary key,
  job_id text not null references public.jobs(job_id) on delete restrict,
  version integer not null default 1,
  title text not null,
  instructions text not null default '',
  mode text not null check (mode in ('business', 'technical')),
  published_state text not null check (published_state in ('draft', 'published', 'archived')),
  duration_ms integer not null check (duration_ms between 300000 and 7200000),
  per_question_timer_enabled boolean not null default true,
  default_question_time_ms integer,
  pass_percent integer not null check (pass_percent between 0 and 100),
  proctoring_policy_id text not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.assessment_question_keys (
  question_id text primary key,
  organization_id text not null references public.organizations(organization_id) on delete cascade,
  category text not null check (category in ('business', 'technical')),
  section text not null,
  difficulty text not null check (difficulty in ('easy', 'medium', 'hard')),
  prompt text not null,
  options jsonb not null,
  correct_option_id text not null,
  points_units integer not null check (points_units > 0),
  penalty_units integer not null default 0 check (penalty_units >= 0 and penalty_units <= points_units),
  time_limit_ms integer,
  version integer not null default 1
);

-- 7. Exam Invitations, Attempts, Results (withheld until HR publishes), Incidents & Reviews
create table if not exists public.exam_invitations (
  invitation_id text primary key,
  application_id text not null references public.applications(application_id) on delete cascade,
  candidate_id uuid not null references auth.users(id),
  assessment_id text not null references public.assessments(assessment_id),
  assessment_version integer not null,
  opens_at_utc timestamptz not null,
  closes_at_utc timestamptz not null check (closes_at_utc > opens_at_utc),
  allowed_attempts integer not null default 1 check (allowed_attempts between 1 and 3),
  used_attempts integer not null default 0,
  status text not null check (status in ('issued','active','completed','expired','revoked')),
  policy_acknowledged_version integer,
  accommodation_extra_time_ms integer not null default 0,
  monitoring_exempt boolean not null default false
);

create table if not exists public.exam_attempts (
  attempt_id text primary key,
  invitation_id text not null references public.exam_invitations(invitation_id) on delete restrict,
  candidate_id uuid not null references auth.users(id),
  assessment_id text not null,
  assessment_version integer not null,
  state text not null check (state in ('notStarted','inProgress','submitting','submitted','expired','cancelled')),
  current_position integer not null default 1,
  total_questions integer not null,
  exam_deadline_utc timestamptz not null,
  question_deadline_utc timestamptz,
  revision integer not null default 1,
  last_ack_sequence integer not null default 0,
  pinned_order jsonb not null,
  accepted_answers jsonb not null default '{}'::jsonb,
  started_at_utc timestamptz,
  submitted_at_utc timestamptz
);

create table if not exists public.exam_results (
  attempt_id text primary key references public.exam_attempts(attempt_id) on delete restrict,
  application_id text not null references public.applications(application_id),
  candidate_id uuid not null references auth.users(id),
  assessment_id text not null,
  assessment_version integer not null,
  raw_units integer not null,
  earned_units integer not null check (earned_units >= 0),
  max_units integer not null check (max_units > 0),
  pass_percent integer not null,
  correct_count integer not null,
  wrong_count integer not null,
  unanswered_count integer not null,
  section_scores jsonb not null default '[]'::jsonb,
  passed boolean not null,
  publication_status text not null check (publication_status in ('withheld','released')),
  graded_at_utc timestamptz not null default now(),
  released_at_utc timestamptz
);

create table if not exists public.integrity_events (
  event_id text primary key,
  session_id text not null,
  attempt_id text not null references public.exam_attempts(attempt_id) on delete cascade,
  sequence integer not null,
  type text not null,
  elapsed_ms integer not null,
  occurred_at_utc timestamptz,
  duration_ms integer,
  confidence double precision,
  model_version text,
  policy_version integer not null default 1,
  source text not null check (source in ('native','simulated')),
  schema_version integer not null default 1,
  detail text,
  unique (session_id, sequence)
);

create table if not exists public.incident_reviews (
  event_id text primary key references public.integrity_events(event_id) on delete cascade,
  reviewer_id uuid references auth.users(id),
  outcome text not null default 'pending' check (outcome in ('pending','dismissed','needsClarification','confirmedPolicyIssue')),
  reason text,
  reviewed_at_utc timestamptz,
  candidate_explanation text,
  review_version integer not null default 1
);

create table if not exists public.notifications (
  notification_id text primary key,
  recipient_id uuid not null references auth.users(id) on delete cascade,
  type text not null,
  title text not null,
  message text not null,
  related_id text,
  action_route text,
  delivery_state text not null default 'queued',
  is_outbox boolean not null default false,
  dedup_key text unique,
  created_at timestamptz not null default now(),
  read_at timestamptz
);

create table if not exists public.interview_invitations (
  interview_id text primary key,
  application_id text not null unique references public.applications(application_id) on delete cascade,
  scheduled_at_utc timestamptz not null,
  location_or_link text not null,
  instructions text not null,
  status text not null check (status in ('scheduled','rescheduled','cancelled','completed')),
  candidate_acknowledged_at timestamptz,
  revision integer not null default 1
);

create table if not exists public.audit_events (
  audit_id text primary key,
  action text not null,
  target_type text not null,
  target_id text not null,
  actor_id uuid not null,
  previous_state text,
  new_state text,
  correlation_id text not null,
  created_at timestamptz not null default now()
);

create table if not exists public.idempotency_ledger (
  actor_id uuid not null,
  operation text not null,
  request_id text not null,
  response_json jsonb not null,
  created_at timestamptz not null default now(),
  primary key (actor_id, operation, request_id)
);

-- =============================================================================
-- DEFAULT-DENY ROW LEVEL SECURITY ON EVERY EXPOSED TABLE
-- =============================================================================
alter table public.organizations enable row level security;
alter table public.org_memberships enable row level security;
alter table public.jobs enable row level security;
alter table public.applications enable row level security;
alter table public.cv_documents enable row level security;
alter table public.cv_insights enable row level security;
alter table public.recruitment_decisions enable row level security;
alter table public.assessments enable row level security;
alter table public.assessment_question_keys enable row level security;
alter table public.exam_invitations enable row level security;
alter table public.exam_attempts enable row level security;
alter table public.exam_results enable row level security;
alter table public.integrity_events enable row level security;
alter table public.incident_reviews enable row level security;
alter table public.notifications enable row level security;
alter table public.interview_invitations enable row level security;
alter table public.audit_events enable row level security;
alter table public.idempotency_ledger enable row level security;

-- Memberships: users can read ONLY their own server-managed memberships (never write).
create policy memberships_read_own on public.org_memberships
  for select to authenticated using (user_id = auth.uid());

-- Jobs: published jobs readable by authenticated users; HR manages own organization jobs.
create policy jobs_read_published on public.jobs
  for select to authenticated
  using (status = 'published' or public.is_org_member(organization_id));

create policy jobs_hr_write on public.jobs
  for all to authenticated
  using (public.is_org_member(organization_id, array['hrManager']))
  with check (public.is_org_member(organization_id, array['hrManager']));

-- Applications: candidate reads own; HR reads organization jobs only.
create policy applications_select_scoped on public.applications
  for select to authenticated
  using (
    candidate_id = auth.uid()
    or exists (
      select 1 from public.jobs j
      where j.job_id = applications.job_id
        and public.is_org_member(j.organization_id)
    )
  );

-- CV insights & Recruitment decisions (with private_note): HR org members ONLY.
create policy cv_insights_hr_only on public.cv_insights
  for select to authenticated
  using (
    exists (
      select 1 from public.applications a
      join public.jobs j on j.job_id = a.job_id
      where a.application_id = cv_insights.application_id
        and public.is_org_member(j.organization_id)
    )
  );

create policy decisions_hr_only on public.recruitment_decisions
  for select to authenticated
  using (
    exists (
      select 1 from public.applications a
      join public.jobs j on j.job_id = a.job_id
      where a.application_id = recruitment_decisions.application_id
        and public.is_org_member(j.organization_id)
    )
  );

-- Question keys: strictly HR org members ONLY — NEVER candidate readable!
create policy question_keys_hr_only on public.assessment_question_keys
  for all to authenticated
  using (public.is_org_member(organization_id, array['hrManager']))
  with check (public.is_org_member(organization_id, array['hrManager']));

-- Exam results: candidate reads ONLY own RELEASED results; HR reads org results.
create policy results_select_scoped on public.exam_results
  for select to authenticated
  using (
    (candidate_id = auth.uid() and publication_status = 'released')
    or exists (
      select 1 from public.applications a
      join public.jobs j on j.job_id = a.job_id
      where a.application_id = exam_results.application_id
        and public.is_org_member(j.organization_id)
    )
  );

-- Notifications: recipient reads & marks own in-app notifications read; outbox HR-only.
create policy notifications_read_own on public.notifications
  for select to authenticated
  using (recipient_id = auth.uid() and is_outbox = false);

create policy notifications_mark_read_own on public.notifications
  for update to authenticated
  using (recipient_id = auth.uid() and is_outbox = false)
  with check (recipient_id = auth.uid() and is_outbox = false);

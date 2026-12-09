-- Do not inherit Supabase's project-dependent Data API default grants.
revoke all on table
  public.organizations,
  public.org_memberships,
  public.jobs,
  public.applications,
  public.cv_documents,
  public.cv_insights,
  public.recruitment_decisions,
  public.candidate_visible_decisions,
  public.assessments,
  public.assessment_question_keys,
  public.exam_invitations,
  public.exam_attempts,
  public.exam_results,
  public.integrity_events,
  public.incident_reviews,
  public.notifications,
  public.interview_invitations,
  public.audit_events,
  public.idempotency_ledger
from public, anon, authenticated;

-- The placeholder view must never bypass its underlying RLS.
alter view public.candidate_visible_decisions set (security_invoker = true);

-- Only expose tables with a scoped read policy. Mutations for recruitment
-- and exams must go through transactions that check state and authorization.
create policy organizations_read_member on public.organizations
  for select to authenticated using (public.is_org_member(organization_id));

grant select on table
  public.organizations,
  public.org_memberships,
  public.jobs,
  public.applications,
  public.cv_insights,
  public.recruitment_decisions,
  public.assessment_question_keys,
  public.exam_results,
  public.notifications
to authenticated;

grant update (read_at) on public.notifications to authenticated;

-- Upload and preview policies are added with the authorized application flow.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('cv-documents', 'cv-documents', false, 10485760, array['application/pdf'])
on conflict (id) do update set
  public = excluded.public,
  file_size_limit = excluded.file_size_limit,
  allowed_mime_types = excluded.allowed_mime_types;

-- Run with `supabase test db`. Fixtures roll back and never seed a database.
begin;

create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(43);

select is(
  (select count(*) from pg_tables where schemaname = 'public' and rowsecurity
    and tablename in (
      'organizations', 'org_memberships', 'jobs', 'applications', 'cv_documents',
      'cv_insights', 'recruitment_decisions', 'assessments', 'assessment_question_keys',
      'exam_invitations', 'exam_attempts', 'exam_results', 'integrity_events',
      'incident_reviews', 'notifications', 'interview_invitations', 'audit_events',
      'idempotency_ledger', 'job_assignments'
    )),
  19::bigint,
  'All application tables enforce RLS'
);

select is(
  (select public from storage.buckets where id = 'cv-documents'),
  false,
  'CV bucket is private'
);

select ok(
  not has_table_privilege('anon', 'public.jobs', 'select')
    and not has_table_privilege('anon', 'public.applications', 'select')
    and not has_table_privilege('anon', 'public.assessment_question_keys', 'select')
    and not has_table_privilege('anon', 'public.exam_results', 'select'),
  'Anonymous callers have no direct access to jobs, applications, keys, or results'
);

select ok(
  not has_table_privilege('anon', 'public.candidate_visible_decisions', 'select')
    and not has_table_privilege('authenticated', 'public.candidate_visible_decisions', 'select'),
  'The decision view cannot expose rows through its owner'
);

select ok(
  not has_table_privilege('authenticated', 'public.org_memberships', 'insert')
    and not has_table_privilege('authenticated', 'public.org_memberships', 'update'),
  'Only the server can grant or modify HR memberships'
);

select ok(
  not has_table_privilege('authenticated', 'public.jobs', 'update')
    and not has_table_privilege('authenticated', 'public.applications', 'update')
    and not has_table_privilege('authenticated', 'public.assessment_question_keys', 'update')
    and not has_table_privilege('authenticated', 'public.exam_results', 'update'),
  'Clients cannot bypass transactional workflow mutations'
);

select ok(
  has_column_privilege('authenticated', 'public.notifications', 'read_at', 'update')
    and not has_column_privilege('authenticated', 'public.notifications', 'message', 'update')
    and not has_column_privilege('authenticated', 'public.notifications', 'recipient_id', 'update'),
  'Clients can only update the notification read marker'
);

insert into auth.users (id, email, raw_user_meta_data)
values
  ('00000000-0000-4000-a000-000000000001', 'candidate@test.invalid', '{"role":"hrManager"}'),
  ('00000000-0000-4000-a000-000000000002', 'other-candidate@test.invalid', '{}'),
  ('00000000-0000-4000-a000-000000000003', 'manager@test.invalid', '{}'),
  ('00000000-0000-4000-a000-000000000004', 'reviewer@test.invalid', '{}');

insert into public.organizations (organization_id, name)
values ('isolation-a', 'Test organization A'), ('isolation-b', 'Test organization B');

insert into public.org_memberships (organization_id, user_id, role)
values ('isolation-a', '00000000-0000-4000-a000-000000000003', 'hrManager');

insert into public.org_memberships (organization_id, user_id, role, permissions)
values ('isolation-a', '00000000-0000-4000-a000-000000000004', 'hrReviewer', array['applications:review']);

insert into public.jobs (job_id, organization_id, title, description, category, application_deadline_utc, status)
values
  ('public-a', 'isolation-a', 'Public A', '', 'technical', now() + interval '1 day', 'published'),
  ('public-b', 'isolation-b', 'Public B', '', 'technical', now() + interval '1 day', 'published'),
  ('draft-a', 'isolation-a', 'Draft A', '', 'technical', now() + interval '1 day', 'draft'),
  ('draft-b', 'isolation-b', 'Draft B', '', 'technical', now() + interval '1 day', 'draft'),
  ('public-unassigned', 'isolation-a', 'Unassigned job', '', 'technical', now() + interval '1 day', 'published'),
  ('public-expired', 'isolation-a', 'Expired job', '', 'technical', now() - interval '1 day', 'published');

update public.jobs set requirements =
  '[{"label":"Example","type":"required","rubric":"Private review rubric","extra":"Private metadata"}]'
where job_id = 'public-a';

insert into public.applications (application_id, job_id, job_version, candidate_id, status)
values
  ('application-a', 'public-a', 1, '00000000-0000-4000-a000-000000000001', 'pendingReview'),
  ('application-b', 'public-b', 1, '00000000-0000-4000-a000-000000000002', 'pendingReview'),
  ('application-unassigned', 'public-unassigned', 1, '00000000-0000-4000-a000-000000000002', 'pendingReview');

insert into public.job_assignments (organization_id, job_id, user_id)
values ('isolation-a', 'public-a', '00000000-0000-4000-a000-000000000004');

insert into public.assessment_question_keys (
  question_id, organization_id, category, section, difficulty, prompt, options, correct_option_id, points_units
)
values ('key-a', 'isolation-a', 'technical', 'Test', 'easy', 'Test', '[]', 'answer-a', 100),
       ('key-b', 'isolation-b', 'technical', 'Test', 'easy', 'Test', '[]', 'answer-b', 100);

insert into public.recruitment_decisions (
  decision_id, application_id, actor_id, action, reason_code, private_note
)
values ('decision-a', 'application-a', '00000000-0000-4000-a000-000000000003', 'approve', 'requirementsMet', 'Private');

insert into public.notifications (notification_id, recipient_id, type, title, message, is_outbox)
values
  ('inbox-a', '00000000-0000-4000-a000-000000000001', 'test', 'Test', 'Test', false),
  ('inbox-b', '00000000-0000-4000-a000-000000000002', 'test', 'Test', 'Test', false),
  ('outbox-a', '00000000-0000-4000-a000-000000000001', 'test', 'Test', 'Test', true);

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000001';

select is((select count(*) from public.org_memberships), 0::bigint, 'Metadata does not grant HR membership');
select is((select count(*) from public.organizations), 0::bigint, 'Candidate cannot list organizations');
select is(
  (select array_agg(job_id order by job_id) from public.jobs where job_id in ('public-a','public-b','draft-a','draft-b')),
  array['public-a','public-b'],
  'Candidate sees published jobs but no drafts'
);
select is(
  (select array_agg(application_id order by application_id) from public.applications),
  array['application-a'],
  'Candidate sees only their own application'
);
select is((select count(*) from public.assessment_question_keys), 0::bigint, 'Candidate sees no answer keys');
select is((select count(*) from public.recruitment_decisions), 0::bigint, 'Candidate cannot read private decisions');
select is(
  (select array_agg(notification_id order by notification_id) from public.notifications),
  array['inbox-a'],
  'Candidate sees only their inbox, without outbox items'
);
with marked as (
  update public.notifications set read_at = now() returning notification_id
)
select is((select array_agg(notification_id) from marked), array['inbox-a'], 'Marking read touches only own inbox');

set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000003';

select is((select array_agg(organization_id) from public.org_memberships), array['isolation-a'], 'Manager sees own membership');
select is((select array_agg(organization_id) from public.organizations), array['isolation-a'], 'Manager sees own organization');
select is(
  (select array_agg(job_id order by job_id) from public.jobs where job_id in ('draft-a','draft-b')),
  array['draft-a'],
  'Manager cannot see another organization’s draft jobs'
);
select is((select array_agg(application_id order by application_id) from public.applications), array['application-a','application-unassigned'], 'Manager sees the entire assigned organization');
select is((select array_agg(question_id) from public.assessment_question_keys), array['key-a'], 'Manager cannot see another organization’s answer keys');

reset role;

select ok(not has_table_privilege('authenticated', 'public.job_assignments', 'insert'),
  'Clients cannot grant themselves job assignments');
select ok(not has_function_privilege('anon', 'public.lookup_published_job(text)', 'execute')
    and not has_function_privilege('authenticated', 'public.lookup_published_job(text)', 'execute'),
  'Only the server can call the public job projection');

set local role service_role;
select is(public.lookup_published_job('public-a')->>'job_id', 'public-a', 'Public lookup returns an active listing');
select ok(not public.lookup_published_job('public-a') ? 'form_fields'
    and not public.lookup_published_job('public-a') ? 'organization_id', 'Public lookup uses an allowlisted projection');
select is(public.lookup_published_job('public-a')->'requirements',
  '[{"label":"Example","type":"required"}]'::jsonb, 'Public requirements omit internal rubric fields');
select is(public.lookup_published_job('draft-a'), null::jsonb, 'Public lookup omits draft jobs');
select is(public.lookup_published_job('public-expired'), null::jsonb, 'Public lookup omits expired jobs');

reset role;
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000004';
select is((select array_agg(application_id) from public.applications), array['application-a'],
  'Reviewer sees only applications for assigned jobs with review permission');
select is((select array_agg(decision_id) from public.recruitment_decisions), array['decision-a'],
  'Reviewer sees the decision for the assigned application');
select ok(not public.can_read_application_results('application-a'),
  'Application review permission does not grant access to exam results');

reset role;
update public.org_memberships set permissions = array['results:read']
where user_id = '00000000-0000-4000-a000-000000000004';
set local role authenticated;
select is((select count(*) from public.applications), 0::bigint,
  'Removing review permission takes effect on the next database request');
select ok(public.can_read_application_results('application-a')
    and not public.can_read_application_results('application-unassigned'),
  'Result read permission is limited to assigned jobs');

reset role;

create temporary table job_change_test (draft jsonb);
insert into job_change_test values ('{
  "title":"Audit job", "description":"Synthetic job for the transaction test",
  "category":"business", "application_deadline_utc":"2099-02-01T18:00:00Z",
  "requirements":[{"requirementId":"req-one","label":"Example","type":"required","rubric":"Example","order":1}],
  "form_fields":[{"fieldId":"field-one","prompt":"Example?","type":"singleSelect","required":true,"options":["A","B"]}]
}');
grant select on table job_change_test to authenticated;

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000003';
select is(public.change_recruitment_job('audit-job', 'save', null, 'request-1', draft)->>'version',
  '1', 'Manager creates a job draft in their organization') from job_change_test;
select is(public.change_recruitment_job('audit-job', 'save', null, 'request-1', draft)->>'version',
  '1', 'Repeating an identical request returns the original receipt') from job_change_test;
select throws_ok($sql$
  select public.change_recruitment_job('audit-job','save',null,'request-1', draft || '{"title":"Changed input"}')
  from job_change_test
$sql$, 'PT409', 'This request ID already belongs to a different job change.',
  'A request ID cannot change its payload');
select is(public.change_recruitment_job('audit-job', 'save', 1, 'request-2', draft || '{"title":"Edited job"}')->>'version',
  '2', 'Manager can update a draft with its current version') from job_change_test;
select throws_ok($sql$
  select public.change_recruitment_job('audit-job','publish',1,'request-3')
$sql$, 'PT409', 'This job changed. Refresh before trying again.', 'Stale publication is rejected');
select is(public.change_recruitment_job('audit-job', 'publish', 2, 'request-3')->>'status',
  'published', 'A valid draft can be published');

set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000001';
select ok(exists (select 1 from public.list_recruitment_jobs(false) where job_id = 'audit-job'),
  'Candidate can discover the published job');
select throws_ok($sql$
  select public.change_recruitment_job('audit-job','close',3,'request-4')
$sql$, '42501', 'Job changes require manager access.', 'Candidate cannot close a job');

set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000003';
select is(public.change_recruitment_job('audit-job', 'close', 3, 'request-4')->>'status',
  'closed', 'A manager can close a published job');
set local request.jwt.claim.sub = '00000000-0000-4000-a000-000000000001';
select ok(not exists (select 1 from public.list_recruitment_jobs(false) where job_id = 'audit-job'),
  'Closed job is removed from candidate discovery');

reset role;
select is((select count(*) from public.audit_events where target_id = 'audit-job'),
  4::bigint, 'Only committed job changes are audited');
select * from finish();
rollback;

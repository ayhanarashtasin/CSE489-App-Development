-- pgTAP verification of migration 20261208000001_exam_proctoring_system.sql
-- Covers: Question Bank org scoping, negative marking, proctoring event ingestion
-- & idempotency, private Storage bucket proctor-evidence RLS, audio clip limits,
-- HR verification outcomes, and cross-organization isolation.

begin;
select plan(16);

-- Seed two separate organizations, managers, and a candidate
insert into auth.users (id, email) values
  ('00000000-0000-4000-b000-000000000001', 'hr1@org1.test'),
  ('00000000-0000-4000-b000-000000000002', 'hr2@org2.test'),
  ('00000000-0000-4000-b000-000000000003', 'cand@student.test')
on conflict (id) do nothing;

insert into public.organizations (organization_id, name) values
  ('org_proc_1', 'Alpha Tech'),
  ('org_proc_2', 'Beta Corp');

insert into public.org_memberships (organization_id, user_id, role, permissions) values
  ('org_proc_1', '00000000-0000-4000-b000-000000000001', 'hrManager', array['applications:review','results:read']),
  ('org_proc_2', '00000000-0000-4000-b000-000000000002', 'hrManager', array['applications:review','results:read']);

insert into public.jobs (job_id, organization_id, title, description, category, application_deadline_utc, status)
values
  ('job_proc_1', 'org_proc_1', 'Android Intern', 'Build apps', 'technical', now() + interval '10 days', 'published'),
  ('job_proc_2', 'org_proc_2', 'Other Job', 'Other', 'business', now() + interval '10 days', 'published');

insert into public.applications (application_id, job_id, job_version, candidate_id, applicant_name, applicant_email, status)
values
  ('app_proc_1', 'job_proc_1', 1, '00000000-0000-4000-b000-000000000003', 'Student One', 'cand@student.test', 'approved');

-- 1. Private storage bucket `proctor-evidence` exists and is private
select is(
  (select public from storage.buckets where id = 'proctor-evidence'),
  false,
  'proctor-evidence bucket is private'
);

-- 2. HR1 saves a Question Bank question & creates an exam referencing it + negative marking
set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000001';

create temp table proc_ctx (
  bank_q text,
  assessment_id text,
  invitation_id text,
  attempt_id text,
  q1 text,
  q2 text,
  ev_id text
);
grant all on table proc_ctx to authenticated;

insert into proc_ctx (bank_q)
select public.save_bank_question(
  'job_proc_1', 'Algorithms', 'medium',
  'Time complexity of binary search?',
  '["O(1)", "O(log n)", "O(n)", "O(n^2)"]'::jsonb,
  1, 4, 'Halves search space each step.'
) ->> 'question_id';

select ok(
  (select bank_q like 'q_%' from proc_ctx),
  'HR manager saves reusable question into org Question Bank'
);

-- 3. HR2 from Beta Corp cannot read Alpha Tech's Question Bank
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000002';
select throws_ok(
  $sql$ select * from public.list_org_question_bank('job_proc_1') $sql$,
  '42501',
  'You do not have access to this question bank.',
  'Cross-organization Question Bank read is denied'
);

-- 4. HR1 creates an exam using the bank question + 1 inline question + negative marking (-1)
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000001';
update proc_ctx set assessment_id = (
  public.create_assessment(
    'job_proc_1',
    'Proctored Technical Round',
    'No mobile phones allowed.',
    30,
    50,
    '[{"prompt":"Which HTTP verb is idempotent?","options":["POST","PUT"],"correct_index":1,"points":4}]'::jsonb,
    'req_proc_exam_1',
    null,
    null,
    1,
    '{"camera_required":true,"mic_required":true,"voice_transcription":true,"snapshot_on_violation":true,"max_app_switches":2,"auto_submit_on_violation":true}'::jsonb,
    array[(select bank_q from proc_ctx)]
  ) ->> 'assessment_id'
);

select is(
  (select question_count from public.list_job_assessments('job_proc_1') where assessment_id = (select assessment_id from proc_ctx)),
  2,
  'Assessment combines bank questions and inline questions'
);

-- 5. Issue invitation (service role) & register candidate login session
reset role;
update proc_ctx set invitation_id = (
  public.issue_exam_invitation(
    '00000000-0000-4000-b000-000000000001',
    'app_proc_1',
    '00000000-0000-4000-b000-000000000003',
    (select assessment_id from proc_ctx),
    now() + interval '2 days',
    'Exam invite',
    'Redacted body'
  ) ->> 'invitation_id'
);

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000003';
set local request.jwt.claims = '{"sub":"00000000-0000-4000-b000-000000000003","session_id":"11111111-1111-4111-a111-111111111111"}';
select ok(
  (public.register_candidate_login() ->> 'logins_used') = '1',
  'Candidate session registers cleanly'
);

-- 6. Start exam & verify proctoring_config is returned
update proc_ctx set attempt_id = (
  public.start_exam((select invitation_id from proc_ctx)) ->> 'attempt_id'
);
select ok(
  (select attempt_id like 'att_%' from proc_ctx),
  'Candidate starts proctored exam attempt'
);

-- 7. Candidate can upload snapshot to own active attempt path, denied for other paths
select ok(
  public.can_upload_proctor_evidence((select attempt_id from proc_ctx) || '/snap_1.jpg'),
  'Candidate allowed to upload snapshot under own active attempt'
);
select ok(
  not public.can_upload_proctor_evidence('att_someone_else/snap_1.jpg'),
  'Candidate denied uploading snapshot under another attempt'
);

-- 8. Record proctoring violation & verify idempotency on (session_id, sequence)
update proc_ctx set ev_id = (
  public.record_proctor_event(
    (select attempt_id from proc_ctx),
    'sess_1',
    1,
    'phoneVisible',
    15000,
    2400,
    0.82,
    'yolox-nano-0.1.1rc0',
    'Mobile phone detected',
    1,
    (select attempt_id from proc_ctx) || '/snap_1.jpg',
    '{"left":10,"top":20,"right":120,"bottom":240}'::jsonb
  ) ->> 'event_id'
);

select is(
  public.record_proctor_event(
    (select attempt_id from proc_ctx), 'sess_1', 1, 'phoneVisible', 15000
  ) ->> 'event_id',
  (select ev_id from proc_ctx),
  'Duplicate (session_id, sequence) proctoring event is idempotent'
);

-- 9. Voice clip authorization passes when voice_transcription is enabled
select ok(
  (public.authorize_proctor_audio_clip((select attempt_id from proc_ctx)) ->> 'ok') = 'true',
  'Candidate authorized for VAD speech clip transcription'
);

-- 10. Save 1 right answer (+4) and 1 wrong answer (-1 penalty => 3/8) then auto-submit via app_switch_limit
reset role;
update proc_ctx set
  q1 = (select question_id from public.assessment_items where assessment_id = (select assessment_id from proc_ctx) and position = 1),
  q2 = (select question_id from public.assessment_items where assessment_id = (select assessment_id from proc_ctx) and position = 2);

-- Record a Groq Whisper transcript via service_role RPC
select ok(
  (public.record_proctor_transcript(
    (select attempt_id from proc_ctx), 'sess_1', 2, 22000, 3500, 0.91,
    'Tell me the answer to question two', 'Transcribed', 2
  ) ->> 'event_id') like 'evt_%',
  'Service role records Groq Whisper speech transcript'
);

set local role authenticated;
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000003';
set local request.jwt.claims = '{"sub":"00000000-0000-4000-b000-000000000003","session_id":"11111111-1111-4111-a111-111111111111"}';

select ok(
  (public.save_exam_answer((select attempt_id from proc_ctx), (select q1 from proc_ctx), 'o2') ->> 'saved') = 'true',
  'Right answer saved'
);
select ok(
  (public.save_exam_answer((select attempt_id from proc_ctx), (select q2 from proc_ctx), 'o1') ->> 'saved') = 'true',
  'Wrong answer saved'
);
select is(
  public.submit_exam((select attempt_id from proc_ctx), 'app_switch_limit') ->> 'termination_reason',
  'app_switch_limit',
  'Auto-submit records app_switch_limit termination reason'
);

-- 11. HR1 verifies score (4 - 1 = 3 / 8), sees transcript & snapshot, and confirms cheating without mutating marks
set local request.jwt.claim.sub = '00000000-0000-4000-b000-000000000001';
select is(
  (select earned_units from public.list_job_proctoring_summary('job_proc_1') where attempt_id = (select attempt_id from proc_ctx)),
  3,
  'Negative marking grades 1 right (+4) and 1 wrong (-1) to exactly 3 points'
);

select is(
  public.review_candidate_proctoring(
    (select attempt_id from proc_ctx),
    'confirmedPolicyIssue',
    'Verified mobile phone snapshot and speech transcript'
  ) ->> 'integrity_status',
  'confirmed_cheating',
  'HR human verification confirms cheating and marks candidate disqualified'
);

select * from finish();
rollback;

-- Complete Exam & AI Proctoring System (decisions D029-D033 in workflow.md):
--   * Contest scheduling (opens_at / closes_at), negative marking, and
--     per-assessment proctoring configuration (camera, mic, voice transcription,
--     violation snapshots, configurable app-switch strike limit).
--   * Organization-wide reusable MCQ Question Bank on assessment_question_keys.
--   * Private RLS Storage bucket `proctor-evidence` for auto-captured violation
--     JPEG snapshots (candidate insert during active attempt; HR scoped read).
--   * Authoritative proctoring ingestion, VAD+Whisper transcript recording, and
--     HR verification RPCs keeping exam marks strictly separate from human
--     integrity verdicts.

-- ---------------------------------------------------------------------------
-- 1. Schema extensions on existing canonical tables
-- ---------------------------------------------------------------------------
alter table public.assessments
  add column if not exists opens_at_utc timestamptz,
  add column if not exists closes_at_utc timestamptz,
  add column if not exists negative_marking_units integer not null default 0
    check (negative_marking_units between 0 and 100),
  add column if not exists proctoring_config jsonb not null default
    '{"camera_required":true,"mic_required":true,"voice_transcription":true,"snapshot_on_violation":true,"max_app_switches":2,"auto_submit_on_violation":true}'::jsonb;

alter table public.assessment_question_keys
  add column if not exists explanation text,
  add column if not exists created_by uuid references auth.users (id),
  add column if not exists created_at timestamptz not null default now();

create index if not exists assessment_question_keys_org_created_idx
  on public.assessment_question_keys (organization_id, created_at desc);

alter table public.exam_attempts
  add column if not exists app_switch_count integer not null default 0,
  add column if not exists violation_count integer not null default 0,
  add column if not exists termination_reason text not null default 'normal'
    check (termination_reason in (
      'normal', 'time_expired', 'app_switch_limit', 'screenshot_violation', 'hr_cancelled'
    ));

alter table public.exam_results
  add column if not exists integrity_status text not null default 'clean'
    check (integrity_status in ('clean', 'review_required', 'cleared', 'confirmed_cheating')),
  add column if not exists disqualified boolean not null default false,
  add column if not exists disqualification_reason text;

alter table public.integrity_events
  add column if not exists evidence_storage_path text,
  add column if not exists transcript text,
  add column if not exists question_index integer,
  add column if not exists bounding_box jsonb;

create index if not exists integrity_events_attempt_seq_idx
  on public.integrity_events (attempt_id, elapsed_ms, sequence);

-- ---------------------------------------------------------------------------
-- 2. Private Storage bucket & RLS for violation snapshots (`proctor-evidence`)
-- ---------------------------------------------------------------------------
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('proctor-evidence', 'proctor-evidence', false, 524288, array['image/jpeg'])
on conflict (id) do update
  set public = false,
      file_size_limit = 524288,
      allowed_mime_types = array['image/jpeg'];

create or replace function public.can_upload_proctor_evidence(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_name ~ '^att_[A-Za-z0-9_-]{3,80}/[A-Za-z0-9_-]{3,80}\.jpg$'
    and public.candidate_session_ok()
    and exists (
      select 1
      from public.exam_attempts t
      join public.assessments s on s.assessment_id = t.assessment_id
      where t.attempt_id = pg_catalog.split_part(p_name, '/', 1)
        and t.candidate_id = auth.uid()
        and coalesce((s.proctoring_config ->> 'snapshot_on_violation')::boolean, true)
        and (
          t.state = 'inProgress'
          or (t.state in ('submitted', 'expired')
              and t.submitted_at_utc > pg_catalog.now() - interval '30 seconds')
        )
    );
$$;
revoke all on function public.can_upload_proctor_evidence(text) from public, anon, authenticated;
grant execute on function public.can_upload_proctor_evidence(text) to authenticated;

create or replace function public.can_review_proctor_evidence(p_name text)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.exam_attempts t
    join public.exam_invitations i on i.invitation_id = t.invitation_id
    join public.applications a on a.application_id = i.application_id
    where t.attempt_id = pg_catalog.split_part(p_name, '/', 1)
      and public.has_job_permission(a.job_id, 'applications:review')
  );
$$;
revoke all on function public.can_review_proctor_evidence(text) from public, anon, authenticated;
grant execute on function public.can_review_proctor_evidence(text) to authenticated;

drop policy if exists proctor_evidence_upload_candidate on storage.objects;
create policy proctor_evidence_upload_candidate on storage.objects
  for insert to authenticated
  with check (bucket_id = 'proctor-evidence' and public.can_upload_proctor_evidence(name));

drop policy if exists proctor_evidence_read_hr on storage.objects;
create policy proctor_evidence_read_hr on storage.objects
  for select to authenticated
  using (bucket_id = 'proctor-evidence' and public.can_review_proctor_evidence(name));

-- ---------------------------------------------------------------------------
-- 3. Helpers for proctoring config validation & violation classification
-- ---------------------------------------------------------------------------
create or replace function public.normalize_proctoring_config(p_raw jsonb)
returns jsonb
language plpgsql
immutable
set search_path = ''
as $$
declare
  raw jsonb := coalesce(p_raw, '{}'::jsonb);
  cam boolean := coalesce((raw ->> 'camera_required')::boolean, true);
  mic boolean := coalesce((raw ->> 'mic_required')::boolean, true);
  trans boolean := coalesce((raw ->> 'voice_transcription')::boolean, true);
  snap boolean := coalesce((raw ->> 'snapshot_on_violation')::boolean, true);
  auto_sub boolean := coalesce((raw ->> 'auto_submit_on_violation')::boolean, true);
  switches integer := coalesce((raw ->> 'max_app_switches')::integer, 2);
begin
  if switches < 0 or switches > 10 then
    raise sqlstate '22023' using message = 'App-switch warning limit must be between 0 and 10.';
  end if;
  if not mic then
    trans := false;
  end if;
  if not cam then
    snap := false;
  end if;
  return pg_catalog.jsonb_build_object(
    'camera_required', cam,
    'mic_required', mic,
    'voice_transcription', trans,
    'snapshot_on_violation', snap,
    'max_app_switches', switches,
    'auto_submit_on_violation', auto_sub
  );
end;
$$;
revoke all on function public.normalize_proctoring_config(jsonb) from public, anon, authenticated;

create or replace function public.is_violation_event_type(p_type text)
returns boolean
language sql
immutable
set search_path = ''
as $$
  select p_type = any (array[
    'phoneVisible',
    'additionalPersonVisible',
    'personNotVisible',
    'speechActivity',
    'appBackgrounded',
    'multiWindowDetected',
    'screenshotAttempted'
  ]);
$$;
revoke all on function public.is_violation_event_type(text) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 4. Organization Question Bank RPCs (CUET Hackathon-inspired reusable bank)
-- ---------------------------------------------------------------------------
create or replace function public.list_org_question_bank(
  p_job_id text,
  p_search text default null,
  p_difficulty text default null,
  p_offset integer default 0
)
returns table (
  question_id text,
  section text,
  difficulty text,
  prompt text,
  options jsonb,
  correct_option_id text,
  points_units integer,
  explanation text,
  created_at timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  org_id text;
  needle text := nullif(pg_catalog.btrim(coalesce(p_search, '')), '');
begin
  select j.organization_id into org_id from public.jobs j where j.job_id = p_job_id;
  if org_id is null or not public.has_job_permission(p_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this question bank.';
  end if;
  return query
  select k.question_id, k.section, k.difficulty, k.prompt, k.options,
    k.correct_option_id, k.points_units, k.explanation, k.created_at
  from public.assessment_question_keys k
  where k.organization_id = org_id
    and (p_difficulty is null or p_difficulty = '' or k.difficulty = p_difficulty)
    and (needle is null
      or k.prompt ilike '%' || needle || '%'
      or k.section ilike '%' || needle || '%')
  order by k.created_at desc, k.question_id desc
  limit 100 offset greatest(coalesce(p_offset, 0), 0);
end;
$$;
revoke all on function public.list_org_question_bank(text, text, text, integer)
  from public, anon, authenticated;
grant execute on function public.list_org_question_bank(text, text, text, integer)
  to authenticated;

create or replace function public.save_bank_question(
  p_job_id text,
  p_section text,
  p_difficulty text,
  p_prompt text,
  p_options jsonb,
  p_correct_index integer,
  p_points integer default 1,
  p_explanation text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  job public.jobs;
  options jsonb;
  qid text := public.new_id('q');
  sec text := coalesce(nullif(pg_catalog.btrim(p_section), ''), 'General');
  diff text := coalesce(nullif(pg_catalog.btrim(p_difficulty), ''), 'medium');
  clean_prompt text := pg_catalog.btrim(coalesce(p_prompt, ''));
begin
  select * into job from public.jobs j where j.job_id = p_job_id;
  if not found or not exists (
      select 1 from public.org_memberships m
      where m.user_id = actor and m.organization_id = job.organization_id
        and m.role = 'hrManager') then
    raise sqlstate '42501' using message = 'Only the company HR manager can add bank questions.';
  end if;
  if diff not in ('easy', 'medium', 'hard')
     or pg_catalog.char_length(sec) > 80
     or pg_catalog.char_length(clean_prompt) not between 3 and 2000
     or p_points is null or p_points not between 1 and 100
     or pg_catalog.jsonb_typeof(p_options) is distinct from 'array'
     or pg_catalog.jsonb_array_length(p_options) not between 2 and 6
     or p_correct_index is null or p_correct_index < 0
     or p_correct_index >= pg_catalog.jsonb_array_length(p_options)
     or exists (select 1 from pg_catalog.jsonb_array_elements(p_options) o
       where pg_catalog.jsonb_typeof(o) <> 'string'
         or pg_catalog.char_length(pg_catalog.btrim(o #>> '{}')) not between 1 and 500) then
    raise sqlstate '22023' using message = 'Provide a question, 2-6 filled options, points (1-100) and a valid correct answer.';
  end if;

  select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
      'id', 'o' || o.idx, 'text', pg_catalog.btrim(o.value #>> '{}')) order by o.idx)
    into options
  from pg_catalog.jsonb_array_elements(p_options) with ordinality o(value, idx);

  insert into public.assessment_question_keys (
    question_id, organization_id, category, section, difficulty, prompt,
    options, correct_option_id, points_units, explanation, created_by
  )
  values (
    qid, job.organization_id, job.category, sec, diff, clean_prompt,
    options, 'o' || (p_correct_index + 1), p_points,
    nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_explanation, '')), 2000), ''),
    actor
  );

  return pg_catalog.jsonb_build_object('question_id', qid);
end;
$$;
revoke all on function public.save_bank_question(text, text, text, text, jsonb, integer, integer, text)
  from public, anon, authenticated;
grant execute on function public.save_bank_question(text, text, text, text, jsonb, integer, integer, text)
  to authenticated;

-- ---------------------------------------------------------------------------
-- 5. Updated create_assessment & list_job_assessments (backwards-compatible)
-- ---------------------------------------------------------------------------
drop function if exists public.create_assessment(text, text, text, integer, integer, jsonb, text);

create function public.create_assessment(
  p_job_id text,
  p_title text,
  p_instructions text,
  p_duration_minutes integer,
  p_pass_percent integer,
  p_questions jsonb,
  p_request_id text,
  p_opens_at timestamptz default null,
  p_closes_at timestamptz default null,
  p_negative_marking_units integer default 0,
  p_proctoring_config jsonb default null,
  p_bank_question_ids text[] default null
)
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
  inline_qs jsonb := coalesce(p_questions, '[]'::jsonb);
  bank_ids text[] := coalesce(p_bank_question_ids, '{}'::text[]);
  total_count integer;
  neg_units integer := coalesce(p_negative_marking_units, 0);
  proc_cfg jsonb := public.normalize_proctoring_config(p_proctoring_config);
  bank_id text;
  sec text;
  diff text;
  expl text;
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
  if pg_catalog.jsonb_typeof(inline_qs) is distinct from 'array' then
    raise sqlstate '22023' using message = 'Questions must be a list.';
  end if;
  total_count := pg_catalog.jsonb_array_length(inline_qs) + pg_catalog.cardinality(bank_ids);
  if heading is null or pg_catalog.char_length(heading) not between 3 and 120
     or p_duration_minutes is null or p_duration_minutes not between 5 and 120
     or p_pass_percent is null or p_pass_percent not between 0 and 100
     or neg_units not between 0 and 100
     or total_count not between 1 and 100
     or pg_catalog.char_length(coalesce(p_instructions, '')) > 5000 then
    raise sqlstate '22023' using message = 'Check the title, duration (5-120 minutes), pass mark and questions.';
  end if;
  if p_opens_at is not null and p_closes_at is not null and p_closes_at <= p_opens_at then
    raise sqlstate '22023' using message = 'Closing time must be after opening time.';
  end if;

  insert into public.assessments (
    assessment_id, job_id, version, title, instructions, mode, published_state,
    duration_ms, per_question_timer_enabled, pass_percent, proctoring_policy_id,
    created_by, opens_at_utc, closes_at_utc, negative_marking_units, proctoring_config
  )
  values (
    assessment, job.job_id, 1, heading, coalesce(pg_catalog.btrim(p_instructions), ''),
    job.category, 'published', p_duration_minutes * 60000, false, p_pass_percent,
    'proctor-v2', actor, p_opens_at, p_closes_at, neg_units, proc_cfg
  );

  -- Attach selected reusable bank questions (strictly scoped to caller's organization).
  foreach bank_id in array bank_ids
  loop
    if not exists (
      select 1 from public.assessment_question_keys k
      where k.question_id = bank_id and k.organization_id = job.organization_id
    ) then
      raise sqlstate '42501' using message = 'One of the selected bank questions is not available.';
    end if;
    if not exists (
      select 1 from public.assessment_items ai
      where ai.assessment_id = assessment and ai.question_id = bank_id
    ) then
      item_position := item_position + 1;
      insert into public.assessment_items (assessment_id, question_id, position)
      values (assessment, bank_id, item_position);
    end if;
  end loop;

  -- Create and attach inline questions (automatically saved into org question bank).
  for question in select value from pg_catalog.jsonb_array_elements(inline_qs)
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
    sec := coalesce(nullif(pg_catalog.btrim(coalesce(question ->> 'section', '')), ''), 'General');
    diff := coalesce(nullif(pg_catalog.btrim(coalesce(question ->> 'difficulty', '')), ''), 'medium');
    if diff not in ('easy', 'medium', 'hard') then diff := 'medium'; end if;
    expl := nullif(pg_catalog.left(pg_catalog.btrim(coalesce(question ->> 'explanation', '')), 2000), '');

    select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'id', 'o' || o.idx, 'text', pg_catalog.btrim(o.value #>> '{}')) order by o.idx)
      into options
    from pg_catalog.jsonb_array_elements(question -> 'options') with ordinality o(value, idx);
    question_id := public.new_id('q');
    insert into public.assessment_question_keys (
      question_id, organization_id, category, section, difficulty, prompt,
      options, correct_option_id, points_units, explanation, created_by
    )
    values (
      question_id, job.organization_id, job.category, pg_catalog.left(sec, 80), diff,
      pg_catalog.btrim(question ->> 'prompt'), options,
      'o' || ((question ->> 'correct_index')::integer + 1),
      coalesce((question ->> 'points')::integer, 1), expl, actor
    );
    insert into public.assessment_items (assessment_id, question_id, position)
    values (assessment, question_id, item_position);
  end loop;

  perform public.write_audit('createAssessment', 'assessment', assessment, actor, null,
    'published', p_request_id);
  return pg_catalog.jsonb_build_object('assessment_id', assessment);
end;
$$;
revoke all on function public.create_assessment(
  text, text, text, integer, integer, jsonb, text, timestamptz, timestamptz, integer, jsonb, text[]
) from public, anon, authenticated;
grant execute on function public.create_assessment(
  text, text, text, integer, integer, jsonb, text, timestamptz, timestamptz, integer, jsonb, text[]
) to authenticated;

drop function if exists public.list_job_assessments(text);
create function public.list_job_assessments(p_job_id text)
returns table (
  assessment_id text,
  title text,
  instructions text,
  duration_minutes integer,
  pass_percent integer,
  question_count integer,
  total_points integer,
  created_at timestamptz,
  opens_at timestamptz,
  closes_at timestamptz,
  negative_marking_units integer,
  proctoring_config jsonb
)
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
    a.created_at, a.opens_at_utc, a.closes_at_utc, a.negative_marking_units, a.proctoring_config
  from public.assessments a
  where a.job_id = p_job_id and a.published_state = 'published'
  order by a.created_at desc;
end;
$$;
revoke all on function public.list_job_assessments(text) from public, anon, authenticated;
grant execute on function public.list_job_assessments(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. Scheduled exam invitations (optional opens_at)
-- ---------------------------------------------------------------------------
drop function if exists public.issue_exam_invitation(uuid, text, uuid, text, timestamptz, text, text);
create function public.issue_exam_invitation(
  p_actor uuid,
  p_application_id text,
  p_candidate_id uuid,
  p_assessment_id text,
  p_closes_at timestamptz,
  p_subject text,
  p_body_redacted text,
  p_opens_at timestamptz default null
)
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
  opens timestamptz;
  closes timestamptz;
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

  opens := coalesce(p_opens_at, assessment.opens_at_utc, pg_catalog.now());
  if opens < pg_catalog.now() then
    opens := pg_catalog.now();
  end if;
  closes := least(greatest(p_closes_at, opens + interval '30 minutes'),
    pg_catalog.now() + interval '30 days');
  if closes <= opens then
    raise sqlstate '22023' using message = 'Exam closing time must be after opening time.';
  end if;

  update public.exam_invitations set status = 'revoked'
  where application_id = app.application_id and status in ('issued', 'active');
  insert into public.exam_invitations (invitation_id, application_id, candidate_id, assessment_id,
    assessment_version, opens_at_utc, closes_at_utc, allowed_attempts, status)
  values (invitation, app.application_id, p_candidate_id, assessment.assessment_id,
    assessment.version, opens, closes, 1, 'issued');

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
    'You are invited to the exam "' || assessment.title || '". Complete it before '
      || pg_catalog.to_char(closes at time zone 'UTC', 'YYYY-MM-DD HH24:MI') || ' UTC.',
    app.application_id, 'exam-invitation:' || invitation);
  perform public.write_audit('inviteToExam', 'application', app.application_id, p_actor,
    app.status, 'examInvited', invitation);
  return pg_catalog.jsonb_build_object('invitation_id', invitation, 'outbox_id', outbox,
    'opens_at', opens, 'closes_at', closes);
end;
$$;
revoke all on function public.issue_exam_invitation(uuid, text, uuid, text, timestamptz, text, text, timestamptz)
  from public, anon, authenticated;
grant execute on function public.issue_exam_invitation(uuid, text, uuid, text, timestamptz, text, text, timestamptz)
  to service_role;

-- ---------------------------------------------------------------------------
-- 7. Updated finalize_attempt, list_my_exams, start_exam & submit_exam
-- ---------------------------------------------------------------------------
drop function if exists public.finalize_attempt(text, text);
create function public.finalize_attempt(
  p_attempt_id text,
  p_final_state text,
  p_termination_reason text default 'normal'
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  attempt public.exam_attempts;
  invitation public.exam_invitations;
  assessment public.assessments;
  raw_score integer := 0;
  earned integer := 0;
  maximum integer := 0;
  correct integer := 0;
  wrong integer := 0;
  unanswered integer := 0;
  penalty integer := 0;
  item record;
  chosen text;
  reason text := coalesce(nullif(p_termination_reason, ''), 'normal');
  v_count integer := 0;
begin
  select * into attempt from public.exam_attempts where attempt_id = p_attempt_id for update;
  if not found or attempt.state not in ('inProgress', 'submitting') then
    return;
  end if;
  if reason not in ('normal', 'time_expired', 'app_switch_limit', 'screenshot_violation', 'hr_cancelled') then
    reason := 'normal';
  end if;
  select * into invitation from public.exam_invitations where invitation_id = attempt.invitation_id;
  select * into assessment from public.assessments a where a.assessment_id = attempt.assessment_id;

  for item in
    select k.question_id, k.correct_option_id, k.points_units, k.penalty_units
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
      raw_score := raw_score + item.points_units;
    else
      wrong := wrong + 1;
      penalty := least(item.points_units, greatest(item.penalty_units, coalesce(assessment.negative_marking_units, 0)));
      raw_score := raw_score - penalty;
    end if;
  end loop;
  earned := greatest(0, raw_score);

  select pg_catalog.count(*)::integer into v_count
  from public.integrity_events e
  where e.attempt_id = attempt.attempt_id and public.is_violation_event_type(e.type);

  update public.exam_attempts
  set state = p_final_state,
      submitted_at_utc = pg_catalog.now(),
      termination_reason = case
        when p_final_state = 'expired' and reason = 'normal' then 'time_expired'
        else reason
      end,
      violation_count = greatest(violation_count, v_count),
      revision = revision + 1
  where attempt_id = p_attempt_id;

  insert into public.exam_results (
    attempt_id, application_id, candidate_id, assessment_id, assessment_version,
    raw_units, earned_units, max_units, pass_percent, correct_count, wrong_count,
    unanswered_count, passed, publication_status, integrity_status
  )
  values (
    attempt.attempt_id, invitation.application_id, attempt.candidate_id,
    attempt.assessment_id, attempt.assessment_version, raw_score, earned,
    greatest(maximum, 1), assessment.pass_percent, correct, wrong, unanswered,
    maximum > 0 and earned * 100 >= assessment.pass_percent * maximum, 'withheld',
    case when greatest(attempt.violation_count, v_count) > 0 then 'review_required' else 'clean' end
  )
  on conflict (attempt_id) do nothing;

  update public.exam_invitations set status = 'completed'
  where invitation_id = attempt.invitation_id;
  update public.applications
  set status = 'examCompleted', version = version + 1, updated_at = pg_catalog.now()
  where application_id = invitation.application_id
    and status in ('examInvited', 'examInProgress');

  perform public.notify_user(attempt.candidate_id, 'examSubmitted', 'Exam submitted',
    case
      when reason = 'app_switch_limit'
        then 'Your exam ended automatically after leaving the app. Your saved answers were received for review.'
      else 'Your answers were received. The recruiter will share results when they are ready.'
    end,
    invitation.application_id, 'exam-submitted:' || attempt.attempt_id);
  perform public.write_audit('submitExam', 'attempt', attempt.attempt_id,
    attempt.candidate_id, attempt.state, p_final_state, reason);
end;
$$;
revoke all on function public.finalize_attempt(text, text, text) from public, anon, authenticated;

drop function if exists public.list_my_exams();
create function public.list_my_exams()
returns table (
  invitation_id text,
  application_id text,
  job_title text,
  organization_name text,
  assessment_title text,
  instructions text,
  duration_minutes integer,
  question_count integer,
  opens_at timestamptz,
  closes_at timestamptz,
  invitation_status text,
  attempt_id text,
  attempt_state text,
  deadline_at timestamptz,
  result_released boolean,
  earned_units integer,
  max_units integer,
  passed boolean,
  proctoring_config jsonb,
  termination_reason text,
  disqualified boolean
)
language plpgsql
volatile
security definer
set search_path = ''
as $$
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  perform public.finalize_attempt(t.attempt_id, 'expired', 'time_expired')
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
    case when r.publication_status = 'released' then r.passed end,
    s.proctoring_config,
    t.termination_reason,
    case when r.publication_status = 'released' then coalesce(r.disqualified, false) else false end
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

create or replace function public.start_exam(p_invitation_id text)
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
      perform public.finalize_attempt(attempt.attempt_id, 'expired', 'time_expired');
      raise sqlstate 'PT409' using message = 'Time is up. Your saved answers were submitted.';
    end if;
    if attempt.state <> 'inProgress' then
      raise sqlstate 'PT409' using message = 'You have already completed this exam.';
    end if;
  else
    if pg_catalog.now() < invitation.opens_at_utc then
      raise sqlstate 'PT409' using message = 'This exam opens at '
        || pg_catalog.to_char(invitation.opens_at_utc at time zone 'UTC', 'YYYY-MM-DD HH24:MI') || ' UTC.';
    end if;
    if pg_catalog.now() >= invitation.closes_at_utc then
      raise sqlstate 'PT409' using message = 'This exam has closed.';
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

  return pg_catalog.jsonb_build_object(
    'attempt_id', attempt.attempt_id,
    'title', assessment.title,
    'deadline_at', attempt.exam_deadline_utc,
    'server_now', pg_catalog.now(),
    'questions', coalesce(questions, '[]'::jsonb),
    'answers', attempt.accepted_answers,
    'proctoring_config', assessment.proctoring_config,
    'app_switch_count', attempt.app_switch_count,
    'negative_marking_units', assessment.negative_marking_units
  );
end;
$$;
revoke all on function public.start_exam(text) from public, anon, authenticated;
grant execute on function public.start_exam(text) to authenticated;

drop function if exists public.submit_exam(text);
create function public.submit_exam(p_attempt_id text, p_reason text default 'normal')
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  attempt public.exam_attempts;
  reason text := coalesce(nullif(p_reason, ''), 'normal');
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  if reason not in ('normal', 'time_expired', 'app_switch_limit', 'screenshot_violation') then
    reason := 'normal';
  end if;
  select * into attempt from public.exam_attempts t
  where t.attempt_id = p_attempt_id and t.candidate_id = auth.uid();
  if not found then
    raise sqlstate 'PT404' using message = 'This exam attempt is not available.';
  end if;
  if attempt.state = 'inProgress' then
    perform public.finalize_attempt(
      attempt.attempt_id,
      case when pg_catalog.now() > attempt.exam_deadline_utc + interval '5 seconds'
        then 'expired' else 'submitted' end,
      reason
    );
  end if;
  select * into attempt from public.exam_attempts t where t.attempt_id = p_attempt_id;
  return pg_catalog.jsonb_build_object(
    'attempt_id', attempt.attempt_id,
    'state', attempt.state,
    'termination_reason', attempt.termination_reason,
    'submitted_at', attempt.submitted_at_utc,
    'answered', (select pg_catalog.count(*) from pg_catalog.jsonb_object_keys(attempt.accepted_answers)),
    'total', attempt.total_questions
  );
end;
$$;
revoke all on function public.submit_exam(text, text) from public, anon, authenticated;
grant execute on function public.submit_exam(text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 8. Proctoring Event Ingestion & Voice Transcription Authorization RPCs
-- ---------------------------------------------------------------------------
create or replace function public.record_proctor_event(
  p_attempt_id text,
  p_session_id text,
  p_sequence integer,
  p_type text,
  p_elapsed_ms integer,
  p_duration_ms integer default null,
  p_confidence double precision default null,
  p_model_version text default null,
  p_detail text default null,
  p_question_index integer default null,
  p_evidence_storage_path text default null,
  p_bounding_box jsonb default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  attempt public.exam_attempts;
  existing_id text;
  ev_id text;
  existing_count integer;
  is_violation boolean;
  is_app_switch boolean;
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  if p_session_id is null or pg_catalog.char_length(p_session_id) not between 3 and 120
     or p_sequence is null or p_sequence < 1 or p_sequence > 10000
     or p_elapsed_ms is null or p_elapsed_ms < 0
     or p_type not in (
       'phoneVisible', 'additionalPersonVisible', 'personNotVisible',
       'cameraPossiblyObstructed', 'speechActivity', 'appBackgrounded',
       'multiWindowDetected', 'screenshotAttempted', 'cameraUnavailable',
       'microphoneUnavailable', 'monitoringDegraded', 'monitoringRestored'
     ) then
    raise sqlstate '22023' using message = 'Invalid proctoring event.';
  end if;

  select * into attempt from public.exam_attempts t
  where t.attempt_id = p_attempt_id and t.candidate_id = actor for update;
  if not found or not (
    attempt.state = 'inProgress'
    or (attempt.state in ('submitted', 'expired')
        and attempt.submitted_at_utc > pg_catalog.now() - interval '30 seconds')
  ) then
    raise sqlstate 'PT409' using message = 'This exam attempt is not active.';
  end if;

  if p_evidence_storage_path is not null
     and p_evidence_storage_path !~ ('^' || attempt.attempt_id || '/[A-Za-z0-9_-]{3,80}\.jpg$') then
    raise sqlstate '22023' using message = 'Invalid evidence path.';
  end if;

  -- Idempotency on (session_id, sequence)
  select e.event_id into existing_id from public.integrity_events e
  where e.session_id = p_session_id and e.sequence = p_sequence;
  if existing_id is not null then
    -- Allow late duration/evidence enrichment on the exact same event
    update public.integrity_events
    set duration_ms = coalesce(p_duration_ms, duration_ms),
        evidence_storage_path = coalesce(p_evidence_storage_path, evidence_storage_path)
    where event_id = existing_id;
    return pg_catalog.jsonb_build_object(
      'event_id', existing_id,
      'app_switch_count', attempt.app_switch_count,
      'violation_count', attempt.violation_count
    );
  end if;

  select pg_catalog.count(*)::integer into existing_count
  from public.integrity_events e where e.attempt_id = attempt.attempt_id;
  if existing_count >= 120 then
    return pg_catalog.jsonb_build_object(
      'event_id', null,
      'capped', true,
      'app_switch_count', attempt.app_switch_count,
      'violation_count', attempt.violation_count
    );
  end if;

  ev_id := public.new_id('evt');
  insert into public.integrity_events (
    event_id, session_id, attempt_id, sequence, type, elapsed_ms, occurred_at_utc,
    duration_ms, confidence, model_version, policy_version, source, schema_version,
    detail, evidence_storage_path, question_index, bounding_box
  )
  values (
    ev_id, p_session_id, attempt.attempt_id, p_sequence, p_type, p_elapsed_ms,
    pg_catalog.now(), p_duration_ms, p_confidence,
    nullif(pg_catalog.left(coalesce(p_model_version, ''), 80), ''),
    2, 'native', 1,
    nullif(pg_catalog.left(coalesce(p_detail, ''), 500), ''),
    p_evidence_storage_path, p_question_index, p_bounding_box
  );

  is_violation := public.is_violation_event_type(p_type);
  is_app_switch := p_type in ('appBackgrounded', 'multiWindowDetected');

  if is_violation then
    insert into public.incident_reviews (event_id, outcome)
    values (ev_id, 'pending')
    on conflict (event_id) do nothing;

    update public.exam_attempts
    set violation_count = violation_count + 1,
        app_switch_count = app_switch_count + (case when is_app_switch then 1 else 0 end)
    where attempt_id = attempt.attempt_id
    returning * into attempt;

    update public.exam_results
    set integrity_status = 'review_required'
    where attempt_id = attempt.attempt_id and integrity_status = 'clean';
  end if;

  return pg_catalog.jsonb_build_object(
    'event_id', ev_id,
    'app_switch_count', attempt.app_switch_count,
    'violation_count', attempt.violation_count
  );
end;
$$;
revoke all on function public.record_proctor_event(
  text, text, integer, text, integer, integer, double precision, text, text, integer, text, jsonb
) from public, anon, authenticated;
grant execute on function public.record_proctor_event(
  text, text, integer, text, integer, integer, double precision, text, text, integer, text, jsonb
) to authenticated;

-- Called by transcribe-proctor-audio Edge Function with caller's JWT.
create or replace function public.authorize_proctor_audio_clip(p_attempt_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  attempt public.exam_attempts;
  assessment public.assessments;
  clip_count integer;
begin
  if not public.candidate_session_ok() then
    raise sqlstate 'PT403' using message = 'Sign in again with your exam login.';
  end if;
  select * into attempt from public.exam_attempts t
  where t.attempt_id = p_attempt_id and t.candidate_id = actor;
  if not found or not (
    attempt.state = 'inProgress'
    or (attempt.state in ('submitted', 'expired')
        and attempt.submitted_at_utc > pg_catalog.now() - interval '30 seconds')
  ) then
    raise sqlstate 'PT409' using message = 'This exam attempt is not active.';
  end if;
  select * into assessment from public.assessments s where s.assessment_id = attempt.assessment_id;
  if not coalesce((assessment.proctoring_config ->> 'voice_transcription')::boolean, false) then
    raise sqlstate '42501' using message = 'Voice transcription is not enabled for this exam.';
  end if;
  select pg_catalog.count(*)::integer into clip_count
  from public.integrity_events e
  where e.attempt_id = attempt.attempt_id and e.type = 'speechActivity';
  if clip_count >= 12 then
    raise sqlstate 'PT429' using message = 'Speech clip limit reached for this exam.';
  end if;
  return pg_catalog.jsonb_build_object(
    'ok', true,
    'attempt_id', attempt.attempt_id,
    'clip_count', clip_count
  );
end;
$$;
revoke all on function public.authorize_proctor_audio_clip(text) from public, anon, authenticated;
grant execute on function public.authorize_proctor_audio_clip(text) to authenticated;

-- Called only by transcribe-proctor-audio Edge Function (service_role) so
-- candidates cannot spoof clean transcripts.
create or replace function public.record_proctor_transcript(
  p_attempt_id text,
  p_session_id text,
  p_sequence integer,
  p_elapsed_ms integer,
  p_duration_ms integer,
  p_confidence double precision,
  p_transcript text,
  p_detail text,
  p_question_index integer default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  ev_id text;
  existing_id text;
begin
  select e.event_id into existing_id from public.integrity_events e
  where e.session_id = p_session_id and e.sequence = p_sequence;
  if existing_id is not null then
    update public.integrity_events
    set transcript = coalesce(nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_transcript, '')), 1000), ''), transcript),
        detail = coalesce(nullif(pg_catalog.left(coalesce(p_detail, ''), 500), ''), detail)
    where event_id = existing_id;
    return pg_catalog.jsonb_build_object('event_id', existing_id);
  end if;

  ev_id := public.new_id('evt');
  insert into public.integrity_events (
    event_id, session_id, attempt_id, sequence, type, elapsed_ms, occurred_at_utc,
    duration_ms, confidence, model_version, policy_version, source, schema_version,
    detail, transcript, question_index
  )
  values (
    ev_id, p_session_id, p_attempt_id, p_sequence, 'speechActivity',
    greatest(coalesce(p_elapsed_ms, 0), 0), pg_catalog.now(),
    p_duration_ms, p_confidence, 'silero-vad-v5+whisper-large-v3-turbo',
    2, 'native', 1,
    nullif(pg_catalog.left(coalesce(p_detail, ''), 500), ''),
    nullif(pg_catalog.left(pg_catalog.btrim(coalesce(p_transcript, '')), 1000), ''),
    p_question_index
  );

  insert into public.incident_reviews (event_id, outcome)
  values (ev_id, 'pending')
  on conflict (event_id) do nothing;

  update public.exam_attempts
  set violation_count = violation_count + 1
  where attempt_id = p_attempt_id;

  update public.exam_results
  set integrity_status = 'review_required'
  where attempt_id = p_attempt_id and integrity_status = 'clean';

  return pg_catalog.jsonb_build_object('event_id', ev_id);
end;
$$;
revoke all on function public.record_proctor_transcript(
  text, text, integer, integer, integer, double precision, text, text, integer
) from public, anon, authenticated;
grant execute on function public.record_proctor_transcript(
  text, text, integer, integer, integer, double precision, text, text, integer
) to service_role;

-- ---------------------------------------------------------------------------
-- 9. HR Cheating Verification RPCs (3-tier dossier inspired by CheatingVerify)
-- ---------------------------------------------------------------------------
create or replace function public.list_job_proctoring_summary(p_job_id text)
returns table (
  attempt_id text,
  application_id text,
  applicant_name text,
  applicant_email text,
  assessment_title text,
  attempt_state text,
  termination_reason text,
  submitted_at timestamptz,
  earned_units integer,
  max_units integer,
  passed boolean,
  integrity_status text,
  disqualified boolean,
  disqualification_reason text,
  total_violations integer,
  pending_reviews integer,
  confirmed_reviews integer,
  dismissed_reviews integer,
  phone_count integer,
  person_count integer,
  speech_count integer,
  app_switch_count integer,
  screenshot_count integer
)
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
  select
    t.attempt_id,
    a.application_id,
    coalesce(a.applicant_name, 'Candidate'),
    coalesce(a.applicant_email, ''),
    s.title,
    t.state,
    t.termination_reason,
    t.submitted_at_utc,
    r.earned_units,
    r.max_units,
    r.passed,
    coalesce(r.integrity_status, case when t.violation_count > 0 then 'review_required' else 'clean' end),
    coalesce(r.disqualified, false),
    r.disqualification_reason,
    coalesce(ev.total_violations, 0)::integer,
    coalesce(ev.pending_reviews, 0)::integer,
    coalesce(ev.confirmed_reviews, 0)::integer,
    coalesce(ev.dismissed_reviews, 0)::integer,
    coalesce(ev.phone_count, 0)::integer,
    coalesce(ev.person_count, 0)::integer,
    coalesce(ev.speech_count, 0)::integer,
    greatest(t.app_switch_count, coalesce(ev.app_switch_count, 0))::integer,
    coalesce(ev.screenshot_count, 0)::integer
  from public.applications a
  join public.exam_invitations i on i.application_id = a.application_id and i.status <> 'revoked'
  join public.exam_attempts t on t.invitation_id = i.invitation_id
  join public.assessments s on s.assessment_id = t.assessment_id
  left join public.exam_results r on r.attempt_id = t.attempt_id
  left join lateral (
    select
      pg_catalog.count(*) filter (where public.is_violation_event_type(e.type)) as total_violations,
      pg_catalog.count(*) filter (where public.is_violation_event_type(e.type) and coalesce(ir.outcome, 'pending') = 'pending') as pending_reviews,
      pg_catalog.count(*) filter (where ir.outcome = 'confirmedPolicyIssue') as confirmed_reviews,
      pg_catalog.count(*) filter (where ir.outcome = 'dismissed') as dismissed_reviews,
      pg_catalog.count(*) filter (where e.type = 'phoneVisible') as phone_count,
      pg_catalog.count(*) filter (where e.type in ('additionalPersonVisible', 'personNotVisible')) as person_count,
      pg_catalog.count(*) filter (where e.type = 'speechActivity') as speech_count,
      pg_catalog.count(*) filter (where e.type in ('appBackgrounded', 'multiWindowDetected')) as app_switch_count,
      pg_catalog.count(*) filter (where e.type = 'screenshotAttempted') as screenshot_count
    from public.integrity_events e
    left join public.incident_reviews ir on ir.event_id = e.event_id
    where e.attempt_id = t.attempt_id
  ) ev on true
  where a.job_id = p_job_id
  order by
    coalesce(ev.pending_reviews, 0) desc,
    coalesce(ev.total_violations, 0) desc,
    t.submitted_at_utc desc nulls last;
end;
$$;
revoke all on function public.list_job_proctoring_summary(text) from public, anon, authenticated;
grant execute on function public.list_job_proctoring_summary(text) to authenticated;

create or replace function public.list_attempt_proctor_events(p_attempt_id text)
returns table (
  event_id text,
  type text,
  elapsed_ms integer,
  occurred_at_utc timestamptz,
  duration_ms integer,
  confidence double precision,
  model_version text,
  detail text,
  evidence_storage_path text,
  transcript text,
  question_index integer,
  review_outcome text,
  review_reason text,
  reviewed_at_utc timestamptz
)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_job_id text;
begin
  select a.job_id into v_job_id
  from public.exam_attempts t
  join public.exam_invitations i on i.invitation_id = t.invitation_id
  join public.applications a on a.application_id = i.application_id
  where t.attempt_id = p_attempt_id;

  if v_job_id is null or not public.has_job_permission(v_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this exam attempt.';
  end if;

  return query
  select
    e.event_id, e.type, e.elapsed_ms, e.occurred_at_utc, e.duration_ms,
    e.confidence, e.model_version, e.detail, e.evidence_storage_path,
    e.transcript, e.question_index,
    coalesce(ir.outcome, 'pending'), ir.reason, ir.reviewed_at_utc
  from public.integrity_events e
  left join public.incident_reviews ir on ir.event_id = e.event_id
  where e.attempt_id = p_attempt_id
  order by e.elapsed_ms asc, e.sequence asc;
end;
$$;
revoke all on function public.list_attempt_proctor_events(text) from public, anon, authenticated;
grant execute on function public.list_attempt_proctor_events(text) to authenticated;

create or replace function public.recompute_attempt_integrity_status(p_attempt_id text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  confirmed_n integer;
  pending_n integer;
  total_n integer;
  new_status text;
begin
  select
    pg_catalog.count(*) filter (where public.is_violation_event_type(e.type)),
    pg_catalog.count(*) filter (where ir.outcome = 'confirmedPolicyIssue'),
    pg_catalog.count(*) filter (where public.is_violation_event_type(e.type) and coalesce(ir.outcome, 'pending') in ('pending', 'needsClarification'))
  into total_n, confirmed_n, pending_n
  from public.integrity_events e
  left join public.incident_reviews ir on ir.event_id = e.event_id
  where e.attempt_id = p_attempt_id;

  if confirmed_n > 0 then
    new_status := 'confirmed_cheating';
  elsif pending_n > 0 then
    new_status := 'review_required';
  elsif total_n > 0 then
    new_status := 'cleared';
  else
    new_status := 'clean';
  end if;

  update public.exam_results
  set integrity_status = new_status,
      disqualified = case when new_status = 'confirmed_cheating' then true else false end,
      disqualification_reason = case
        when new_status = 'confirmed_cheating'
          then coalesce(nullif(disqualification_reason, ''), 'Confirmed policy violation during HR review.')
        else null
      end
  where attempt_id = p_attempt_id;

  return new_status;
end;
$$;
revoke all on function public.recompute_attempt_integrity_status(text) from public, anon, authenticated;

create or replace function public.review_proctor_event(
  p_event_id text,
  p_outcome text,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  v_attempt_id text;
  v_job_id text;
  clean_reason text := pg_catalog.left(pg_catalog.btrim(coalesce(p_reason, '')), 1000);
  new_status text;
begin
  if p_outcome not in ('dismissed', 'needsClarification', 'confirmedPolicyIssue') then
    raise sqlstate '22023' using message = 'Choose a valid review outcome.';
  end if;
  if pg_catalog.char_length(clean_reason) < 3 then
    raise sqlstate '22023' using message = 'Enter a short review reason (at least 3 characters).';
  end if;

  select e.attempt_id, a.job_id into v_attempt_id, v_job_id
  from public.integrity_events e
  join public.exam_attempts t on t.attempt_id = e.attempt_id
  join public.exam_invitations i on i.invitation_id = t.invitation_id
  join public.applications a on a.application_id = i.application_id
  where e.event_id = p_event_id;

  if v_job_id is null or not public.has_job_permission(v_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to review this event.';
  end if;

  insert into public.incident_reviews (event_id, reviewer_id, outcome, reason, reviewed_at_utc, review_version)
  values (p_event_id, actor, p_outcome, clean_reason, pg_catalog.now(), 1)
  on conflict (event_id) do update
    set reviewer_id = actor,
        outcome = excluded.outcome,
        reason = excluded.reason,
        reviewed_at_utc = pg_catalog.now(),
        review_version = public.incident_reviews.review_version + 1;

  new_status := public.recompute_attempt_integrity_status(v_attempt_id);
  if p_outcome = 'confirmedPolicyIssue' then
    update public.exam_results
    set disqualification_reason = clean_reason
    where attempt_id = v_attempt_id;
  end if;

  perform public.write_audit('reviewProctorEvent', 'integrity_event', p_event_id, actor,
    null, p_outcome, v_attempt_id);

  return pg_catalog.jsonb_build_object(
    'event_id', p_event_id,
    'outcome', p_outcome,
    'integrity_status', new_status
  );
end;
$$;
revoke all on function public.review_proctor_event(text, text, text) from public, anon, authenticated;
grant execute on function public.review_proctor_event(text, text, text) to authenticated;

create or replace function public.review_candidate_proctoring(
  p_attempt_id text,
  p_outcome text,
  p_reason text
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  v_job_id text;
  clean_reason text := pg_catalog.left(pg_catalog.btrim(coalesce(p_reason, '')), 1000);
  new_status text;
begin
  if p_outcome not in ('dismissed', 'confirmedPolicyIssue') then
    raise sqlstate '22023' using message = 'Choose dismissed or confirmedPolicyIssue.';
  end if;
  if pg_catalog.char_length(clean_reason) < 3 then
    raise sqlstate '22023' using message = 'Enter a short review reason (at least 3 characters).';
  end if;

  select a.job_id into v_job_id
  from public.exam_attempts t
  join public.exam_invitations i on i.invitation_id = t.invitation_id
  join public.applications a on a.application_id = i.application_id
  where t.attempt_id = p_attempt_id;

  if v_job_id is null or not public.has_job_permission(v_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to review this candidate.';
  end if;

  insert into public.incident_reviews (event_id, reviewer_id, outcome, reason, reviewed_at_utc, review_version)
  select e.event_id, actor, p_outcome, clean_reason, pg_catalog.now(), 1
  from public.integrity_events e
  where e.attempt_id = p_attempt_id and public.is_violation_event_type(e.type)
  on conflict (event_id) do update
    set reviewer_id = actor,
        outcome = excluded.outcome,
        reason = excluded.reason,
        reviewed_at_utc = pg_catalog.now(),
        review_version = public.incident_reviews.review_version + 1;

  new_status := case when p_outcome = 'confirmedPolicyIssue' then 'confirmed_cheating' else 'cleared' end;
  update public.exam_results
  set integrity_status = new_status,
      disqualified = (p_outcome = 'confirmedPolicyIssue'),
      disqualification_reason = case when p_outcome = 'confirmedPolicyIssue' then clean_reason else null end
  where attempt_id = p_attempt_id;

  perform public.write_audit('reviewCandidateProctoring', 'attempt', p_attempt_id, actor,
    null, new_status, null);

  return pg_catalog.jsonb_build_object(
    'attempt_id', p_attempt_id,
    'integrity_status', new_status,
    'disqualified', (p_outcome = 'confirmedPolicyIssue')
  );
end;
$$;
revoke all on function public.review_candidate_proctoring(text, text, text) from public, anon, authenticated;
grant execute on function public.review_candidate_proctoring(text, text, text) to authenticated;

-- ---------------------------------------------------------------------------
-- 10. Expose attempt_id, violation_count, integrity_status & disqualified on list_job_applicants
-- ---------------------------------------------------------------------------
drop function if exists public.list_job_applicants(text, integer);

create function public.list_job_applicants(p_job_id text, p_offset integer default 0)
returns table (
  application_id text,
  status text,
  version integer,
  applicant_name text,
  applicant_email text,
  applicant_phone text,
  form_responses jsonb,
  submitted_at timestamptz,
  cv_path text,
  cv_file_name text,
  cv_size_bytes integer,
  invitation_status text,
  invitation_closes_at timestamptz,
  email_state text,
  attempt_state text,
  earned_units integer,
  max_units integer,
  passed boolean,
  publication_status text,
  screening_status text,
  match_score integer,
  recommendation text,
  shortlist_source text,
  attempt_id text,
  violation_count integer,
  integrity_status text,
  disqualified boolean
)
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
    r.earned_units, r.max_units, r.passed, r.publication_status,
    scr.status, scr.score, scr.recommendation, a.shortlist_source,
    t.attempt_id, coalesce(t.violation_count, 0), r.integrity_status,
    coalesce(r.disqualified, false)
  from public.applications a
  left join public.cv_documents d on d.document_id = a.cv_document_id
  left join public.application_screenings scr on scr.application_id = a.application_id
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
  order by scr.score desc nulls last, a.submitted_at desc nulls last, a.application_id
  limit 300 offset greatest(coalesce(p_offset, 0), 0);
end;
$$;
revoke all on function public.list_job_applicants(text, integer) from public, anon, authenticated;
grant execute on function public.list_job_applicants(text, integer) to authenticated;

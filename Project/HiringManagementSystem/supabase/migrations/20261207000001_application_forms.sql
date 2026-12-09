-- Shareable application forms and AI-assisted screening (decisions D024-D027).
--
--   * HR builds a form (fields chosen by HR) for a job and shares one public
--     link. Applicants open it in a browser, answer, and upload a PDF CV.
--   * The screen-application Edge Function parses the CV, compares answers and
--     CV evidence with the job requirements and the form's screening rules,
--     stores a match score, and (if HR left it on) moves applicants at or above
--     the pass mark to Shortlisted. The AI never declines anyone.

-- ---------------------------------------------------------------------------
-- 1. Tables
-- ---------------------------------------------------------------------------
create table public.application_forms (
  form_id text primary key,
  job_id text not null unique references public.jobs (job_id) on delete cascade,
  slug text not null unique check (slug ~ '^[0-9a-f]{12}$'),
  title text not null check (char_length(btrim(title)) between 3 and 120),
  intro text not null default '' check (char_length(intro) <= 2000),
  fields jsonb not null default '[]'::jsonb,
  screening jsonb not null default '{}'::jsonb,
  is_open boolean not null default false,
  version integer not null default 1,
  created_by uuid references auth.users (id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

alter table public.applications
  add column form_id text references public.application_forms (form_id) on delete set null,
  add column shortlist_source text check (shortlist_source in ('hr', 'ai'));

create table public.application_screenings (
  application_id text primary key references public.applications (application_id) on delete cascade,
  status text not null default 'queued'
    check (status in ('queued', 'processing', 'done', 'unreadable', 'failed')),
  attempts integer not null default 0,
  started_at timestamptz,
  completed_at timestamptz,
  profile jsonb,
  findings jsonb,
  rules jsonb,
  score integer check (score between 0 and 100),
  recommendation text check (recommendation in ('shortlist', 'review')),
  model text,
  error text,
  text_chars integer,
  created_at timestamptz not null default now()
);
create index application_screenings_status_idx on public.application_screenings (status, started_at);

alter table public.application_forms enable row level security;
alter table public.application_screenings enable row level security;
revoke all on public.application_forms, public.application_screenings from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 2. Validation helpers
-- ---------------------------------------------------------------------------
create function public.validate_form_fields(p_fields jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  f jsonb;
  ids text[] := '{}'::text[];
  semantics text[] := '{}'::text[];
  result jsonb := '[]'::jsonb;
  id text;
  kind text;
  sem text;
  label text;
  help text;
  required boolean;
  opts jsonb;
  min_value numeric;
  max_value numeric;
begin
  if pg_catalog.jsonb_typeof(p_fields) is distinct from 'array'
     or pg_catalog.jsonb_array_length(p_fields) > 30 then
    raise sqlstate '22023' using message = 'A form can have up to 30 questions.';
  end if;
  for f in select value from pg_catalog.jsonb_array_elements(p_fields)
  loop
    if pg_catalog.jsonb_typeof(f) <> 'object' then
      raise sqlstate '22023' using message = 'Check the form questions.';
    end if;
    id := f ->> 'fieldId';
    kind := f ->> 'kind';
    sem := nullif(f ->> 'semantic', '');
    label := pg_catalog.btrim(coalesce(f ->> 'label', ''));
    help := nullif(pg_catalog.btrim(coalesce(f ->> 'help', '')), '');
    if id is null or id !~ '^[a-z][A-Za-z0-9]{1,39}$'
       or pg_catalog.lower(id) = any (array['fullname', 'name', 'email', 'phone', 'cv', 'resume'])
       or pg_catalog.lower(id) = any (ids) then
      raise sqlstate '22023' using message = 'Each question needs a unique ID (name, email, phone and cv are built in).';
    end if;
    ids := ids || pg_catalog.lower(id);
    if kind is null or kind not in ('text', 'longText', 'email', 'number', 'select', 'yesNo', 'url') then
      raise sqlstate '22023' using message = 'Choose a valid answer type for "' || label || '".';
    end if;
    if pg_catalog.char_length(label) not between 1 and 120 then
      raise sqlstate '22023' using message = 'Every question needs a label of up to 120 characters.';
    end if;
    if help is not null and pg_catalog.char_length(help) > 200 then
      raise sqlstate '22023' using message = 'Help text can be up to 200 characters.';
    end if;
    if f ? 'required' and pg_catalog.jsonb_typeof(f -> 'required') <> 'boolean' then
      raise sqlstate '22023' using message = 'Check the required setting for "' || label || '".';
    end if;
    required := coalesce((f ->> 'required')::boolean, false);

    opts := '[]'::jsonb;
    if kind = 'select' then
      if pg_catalog.jsonb_typeof(f -> 'options') is distinct from 'array'
         or pg_catalog.jsonb_array_length(f -> 'options') not between 2 and 30
         or exists (select 1 from pg_catalog.jsonb_array_elements(f -> 'options') o
           where pg_catalog.jsonb_typeof(o) <> 'string'
             or pg_catalog.char_length(pg_catalog.btrim(o #>> '{}')) not between 1 and 100)
         or (select pg_catalog.count(distinct pg_catalog.btrim(o #>> '{}'))
           from pg_catalog.jsonb_array_elements(f -> 'options') o)
           <> pg_catalog.jsonb_array_length(f -> 'options') then
        raise sqlstate '22023' using message = '"' || label || '" needs 2-30 different options.';
      end if;
      select pg_catalog.jsonb_agg(pg_catalog.btrim(o #>> '{}')) into opts
      from pg_catalog.jsonb_array_elements(f -> 'options') o;
    end if;

    min_value := null;
    max_value := null;
    if kind = 'number' then
      if f ? 'min' and pg_catalog.jsonb_typeof(f -> 'min') = 'number' then
        min_value := (f ->> 'min')::numeric;
      end if;
      if f ? 'max' and pg_catalog.jsonb_typeof(f -> 'max') = 'number' then
        max_value := (f ->> 'max')::numeric;
      end if;
      if min_value is not null and max_value is not null and min_value >= max_value then
        raise sqlstate '22023' using message = 'The minimum must be below the maximum for "' || label || '".';
      end if;
    end if;

    if sem is not null then
      if not (
        (sem in ('university', 'degree') and kind in ('text', 'select'))
        or (sem in ('cgpa', 'graduationYear') and kind = 'number')
        or (sem in ('linkedin', 'github', 'portfolio') and kind = 'url')
        or (sem = 'coverNote' and kind = 'longText')
      ) or sem = any (semantics) then
        raise sqlstate '22023' using message = 'Check the question type for "' || label || '".';
      end if;
      semantics := semantics || sem;
      if sem = 'cgpa' then
        min_value := coalesce(min_value, 0);
        max_value := coalesce(max_value, 4);
      end if;
    end if;

    result := result || pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
      'fieldId', id, 'kind', kind, 'label', label, 'required', required,
      'options', opts, 'min', min_value, 'max', max_value, 'semantic', sem, 'help', help));
  end loop;
  return result;
end;
$$;
revoke all on function public.validate_form_fields(jsonb) from public, anon, authenticated;

create function public.validate_form_screening(p_screening jsonb, p_fields jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  s jsonb := coalesce(p_screening, '{}'::jsonb);
  min_cgpa numeric;
  cgpa_max numeric;
  has_university boolean;
  universities jsonb := '[]'::jsonb;
  uni_rule text;
  pass integer;
  auto boolean;
begin
  if pg_catalog.jsonb_typeof(s) <> 'object' then
    raise sqlstate '22023' using message = 'Check the screening settings.';
  end if;
  select (f ->> 'max')::numeric into cgpa_max
  from pg_catalog.jsonb_array_elements(p_fields) f where f ->> 'semantic' = 'cgpa';
  select exists (select 1 from pg_catalog.jsonb_array_elements(p_fields) f
    where f ->> 'semantic' = 'university') into has_university;

  if s ? 'minCgpa' and pg_catalog.jsonb_typeof(s -> 'minCgpa') = 'number' then
    min_cgpa := (s ->> 'minCgpa')::numeric;
    if cgpa_max is null then
      raise sqlstate '22023' using message = 'Add a CGPA question to use the minimum CGPA rule.';
    end if;
    if min_cgpa < 0 or min_cgpa > cgpa_max then
      raise sqlstate '22023' using message = 'The minimum CGPA must be between 0 and ' || cgpa_max || '.';
    end if;
  end if;

  if s ? 'universities' then
    if pg_catalog.jsonb_typeof(s -> 'universities') <> 'array'
       or pg_catalog.jsonb_array_length(s -> 'universities') > 30
       or exists (select 1 from pg_catalog.jsonb_array_elements(s -> 'universities') u
         where pg_catalog.jsonb_typeof(u) <> 'string'
           or pg_catalog.char_length(pg_catalog.btrim(u #>> '{}')) not between 2 and 120) then
      raise sqlstate '22023' using message = 'List up to 30 universities (2-120 characters each).';
    end if;
    select coalesce(pg_catalog.jsonb_agg(distinct pg_catalog.btrim(u #>> '{}')), '[]'::jsonb) into universities
    from pg_catalog.jsonb_array_elements(s -> 'universities') u;
    if pg_catalog.jsonb_array_length(universities) > 0 and not has_university then
      raise sqlstate '22023' using message = 'Add a University question to use the university list.';
    end if;
  end if;

  uni_rule := coalesce(s ->> 'universityRule', 'preferred');
  if uni_rule not in ('preferred', 'required') then
    raise sqlstate '22023' using message = 'Choose preferred or required for the university list.';
  end if;
  if s ? 'passScore' and (pg_catalog.jsonb_typeof(s -> 'passScore') <> 'number'
      or (s ->> 'passScore')::numeric not between 0 and 100) then
    raise sqlstate '22023' using message = 'The pass mark must be between 0 and 100.';
  end if;
  pass := coalesce(round((s ->> 'passScore')::numeric), 70);
  if s ? 'autoShortlist' and pg_catalog.jsonb_typeof(s -> 'autoShortlist') <> 'boolean' then
    raise sqlstate '22023' using message = 'Check the auto-shortlist setting.';
  end if;
  auto := coalesce((s ->> 'autoShortlist')::boolean, true);

  return pg_catalog.jsonb_strip_nulls(pg_catalog.jsonb_build_object(
    'minCgpa', min_cgpa, 'universities', universities, 'universityRule', uni_rule,
    'passScore', pass, 'autoShortlist', auto));
end;
$$;
revoke all on function public.validate_form_screening(jsonb, jsonb) from public, anon, authenticated;

-- Validates applicant answers against the form and returns the stored values.
create function public.validate_form_answers(p_fields jsonb, p_answers jsonb)
returns jsonb
language plpgsql
stable
set search_path = ''
as $$
declare
  f jsonb;
  v jsonb;
  id text;
  kind text;
  label text;
  text_value text;
  max_len integer;
  number_value numeric;
  result jsonb := '{}'::jsonb;
begin
  for f in select value from pg_catalog.jsonb_array_elements(p_fields)
  loop
    id := f ->> 'fieldId';
    kind := f ->> 'kind';
    label := f ->> 'label';
    v := p_answers -> id;
    if v is null or pg_catalog.jsonb_typeof(v) = 'null'
       or (pg_catalog.jsonb_typeof(v) = 'string' and pg_catalog.btrim(v #>> '{}') = '') then
      if (f ->> 'required')::boolean then
        raise sqlstate '22023' using message = 'Please answer "' || label || '".';
      end if;
      continue;
    end if;

    if kind in ('text', 'longText', 'email', 'url', 'select') then
      if pg_catalog.jsonb_typeof(v) <> 'string' then
        raise sqlstate '22023' using message = 'Check your answer for "' || label || '".';
      end if;
      text_value := pg_catalog.btrim(v #>> '{}');
      max_len := case kind when 'longText' then 3000 else 300 end;
      if pg_catalog.char_length(text_value) > max_len then
        raise sqlstate '22023' using message = 'Your answer for "' || label || '" is too long.';
      end if;
      if kind = 'email' and text_value !~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$' then
        raise sqlstate '22023' using message = 'Enter a valid email address for "' || label || '".';
      end if;
      if kind = 'url' and text_value !~ '^https?://[^[:space:]]{3,300}$' then
        raise sqlstate '22023' using message = 'Enter a link starting with http:// or https:// for "' || label || '".';
      end if;
      if kind = 'select' and not (f -> 'options' ? text_value) then
        raise sqlstate '22023' using message = 'Choose one of the listed options for "' || label || '".';
      end if;
      result := result || pg_catalog.jsonb_build_object(id, text_value);
    elsif kind = 'number' then
      if pg_catalog.jsonb_typeof(v) = 'number' then
        number_value := (v #>> '{}')::numeric;
      elsif pg_catalog.jsonb_typeof(v) = 'string' and pg_catalog.btrim(v #>> '{}') ~ '^-?[0-9]{1,12}(\.[0-9]{1,6})?$' then
        number_value := pg_catalog.btrim(v #>> '{}')::numeric;
      else
        raise sqlstate '22023' using message = 'Enter a number for "' || label || '".';
      end if;
      if (f ? 'min' and number_value < (f ->> 'min')::numeric)
         or (f ? 'max' and number_value > (f ->> 'max')::numeric) then
        raise sqlstate '22023' using message = 'Check the value for "' || label || '"'
          || coalesce(' (' || (f ->> 'min') || ' to ' || (f ->> 'max') || ')', '') || '.';
      end if;
      result := result || pg_catalog.jsonb_build_object(id, number_value);
    elsif kind = 'yesNo' then
      if pg_catalog.jsonb_typeof(v) <> 'boolean' then
        raise sqlstate '22023' using message = 'Choose Yes or No for "' || label || '".';
      end if;
      result := result || pg_catalog.jsonb_build_object(id, v);
    end if;
  end loop;
  return result;
end;
$$;
revoke all on function public.validate_form_answers(jsonb, jsonb) from public, anon, authenticated;

-- ---------------------------------------------------------------------------
-- 3. HR: build the form and open or close the link
-- ---------------------------------------------------------------------------
create function public.form_to_json(p_form public.application_forms)
returns jsonb
language sql
stable
set search_path = ''
as $$
  select pg_catalog.jsonb_build_object(
    'form_id', p_form.form_id, 'job_id', p_form.job_id, 'slug', p_form.slug,
    'title', p_form.title, 'intro', p_form.intro, 'fields', p_form.fields,
    'screening', p_form.screening, 'is_open', p_form.is_open, 'version', p_form.version);
$$;
revoke all on function public.form_to_json(public.application_forms) from public, anon, authenticated;

create function public.save_application_form(p_job_id text, p_title text, p_intro text,
  p_fields jsonb, p_screening jsonb)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  job public.jobs;
  existing public.application_forms;
  v_fields jsonb;
  v_screening jsonb;
  saved public.application_forms;
begin
  select * into job from public.jobs j where j.job_id = p_job_id;
  if not found or not exists (
      select 1 from public.org_memberships m
      where m.user_id = actor and m.organization_id = job.organization_id
        and m.role = 'hrManager') then
    raise sqlstate '42501' using message = 'Only the company HR manager can edit application forms.';
  end if;
  if pg_catalog.char_length(pg_catalog.btrim(coalesce(p_title, ''))) not between 3 and 120
     or pg_catalog.char_length(coalesce(p_intro, '')) > 2000 then
    raise sqlstate '22023' using message = 'Give the form a title of 3-120 characters.';
  end if;
  v_fields := public.validate_form_fields(coalesce(p_fields, '[]'::jsonb));
  v_screening := public.validate_form_screening(p_screening, v_fields);

  select * into existing from public.application_forms f where f.job_id = p_job_id for update;
  if found then
    update public.application_forms set title = pg_catalog.btrim(p_title),
      intro = pg_catalog.btrim(coalesce(p_intro, '')), fields = v_fields, screening = v_screening,
      version = version + 1, updated_at = pg_catalog.now()
    where form_id = existing.form_id returning * into saved;
  else
    insert into public.application_forms (form_id, job_id, slug, title, intro, fields,
      screening, created_by)
    values (public.new_id('form'), p_job_id,
      pg_catalog.substr(pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', ''), 1, 12),
      pg_catalog.btrim(p_title), pg_catalog.btrim(coalesce(p_intro, '')), v_fields, v_screening, actor)
    returning * into saved;
  end if;
  perform public.write_audit('saveApplicationForm', 'form', saved.form_id, actor, null,
    'saved', null);
  return public.form_to_json(saved);
end;
$$;
revoke all on function public.save_application_form(text, text, text, jsonb, jsonb)
  from public, anon, authenticated;
grant execute on function public.save_application_form(text, text, text, jsonb, jsonb) to authenticated;

create function public.get_application_form(p_job_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  found_form public.application_forms;
begin
  if not public.has_job_permission(p_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this job.';
  end if;
  select * into found_form from public.application_forms f where f.job_id = p_job_id;
  if not found then
    return null;
  end if;
  return public.form_to_json(found_form);
end;
$$;
revoke all on function public.get_application_form(text) from public, anon, authenticated;
grant execute on function public.get_application_form(text) to authenticated;

create function public.set_form_open(p_job_id text, p_open boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  job public.jobs;
  saved public.application_forms;
begin
  select * into job from public.jobs j where j.job_id = p_job_id;
  if not found or not exists (
      select 1 from public.org_memberships m
      where m.user_id = actor and m.organization_id = job.organization_id
        and m.role = 'hrManager') then
    raise sqlstate '42501' using message = 'Only the company HR manager can open or close the link.';
  end if;
  update public.application_forms set is_open = coalesce(p_open, false),
    version = version + 1, updated_at = pg_catalog.now()
  where job_id = p_job_id returning * into saved;
  if not found then
    raise sqlstate 'PT404' using message = 'Create the form first.';
  end if;
  perform public.write_audit(case when saved.is_open then 'openApplicationForm' else 'closeApplicationForm' end,
    'form', saved.form_id, actor, null, case when saved.is_open then 'open' else 'closed' end, null);
  return public.form_to_json(saved);
end;
$$;
revoke all on function public.set_form_open(text, boolean) from public, anon, authenticated;
grant execute on function public.set_form_open(text, boolean) to authenticated;

-- ---------------------------------------------------------------------------
-- 4. Public form: read, submit and finalize
-- ---------------------------------------------------------------------------
create function public.get_public_form(p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  form public.application_forms;
  job public.jobs;
  company text;
  accepting boolean;
  reason text;
begin
  if p_slug is null or p_slug !~ '^[0-9a-f]{12}$' then
    raise sqlstate 'PT404' using message = 'This application link is not valid.';
  end if;
  select * into form from public.application_forms f where f.slug = p_slug;
  if not found then
    raise sqlstate 'PT404' using message = 'This application link is not valid.';
  end if;
  select * into job from public.jobs j where j.job_id = form.job_id;
  select o.name into company from public.organizations o where o.organization_id = job.organization_id;
  accepting := form.is_open and job.status = 'published'
    and job.application_deadline_utc > pg_catalog.now();
  reason := case
    when accepting then null
    when job.application_deadline_utc <= pg_catalog.now() then 'The application deadline has passed.'
    else 'This form is not accepting applications right now.'
  end;
  return pg_catalog.jsonb_build_object(
    'title', form.title, 'intro', form.intro, 'job_title', job.title, 'company', company,
    'description', job.description, 'deadline', job.application_deadline_utc,
    'requirements', coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object('label', r.value ->> 'label', 'type', r.value ->> 'type')
        order by r.position)
      from pg_catalog.jsonb_array_elements(
        case pg_catalog.jsonb_typeof(job.requirements) when 'array' then job.requirements
        else '[]'::jsonb end) with ordinality r(value, position)
      where pg_catalog.jsonb_typeof(r.value -> 'label') = 'string'
    ), '[]'::jsonb),
    'fields', form.fields, 'accepting', accepting, 'closed_reason', reason,
    'consent_text', 'I agree that ' || company || ' may store and review my details, answers and CV '
      || 'for this recruitment, and that my CV is analysed by an AI service to help the hiring '
      || 'team compare it with the job requirements. People, not AI, make the hiring decisions.');
end;
$$;
revoke all on function public.get_public_form(text) from public, anon, authenticated;
grant execute on function public.get_public_form(text) to anon, authenticated;

create function public.submit_form_application(p_slug text, p_full_name text, p_email text,
  p_phone text, p_responses jsonb, p_consent boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  form public.application_forms;
  job public.jobs;
  email text := pg_catalog.lower(pg_catalog.btrim(p_email));
  person text := pg_catalog.btrim(p_full_name);
  phone text := nullif(pg_catalog.btrim(p_phone), '');
  answers jsonb;
  existing public.applications;
  app_id text;
  token text := pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', '')
    || pg_catalog.replace(pg_catalog.gen_random_uuid()::text, '-', '');
  recent integer;
  form_recent integer;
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
  if pg_catalog.jsonb_typeof(coalesce(p_responses, '{}'::jsonb)) <> 'object'
     or pg_catalog.octet_length(coalesce(p_responses, '{}'::jsonb)::text) > 40000 then
    raise sqlstate '22023' using message = 'Check your answers.';
  end if;

  select * into form from public.application_forms f where f.slug = p_slug;
  if not found then
    raise sqlstate 'PT404' using message = 'This application link is not valid.';
  end if;
  select * into job from public.jobs j
  where j.job_id = form.job_id and j.status = 'published'
    and j.application_deadline_utc > pg_catalog.now();
  if not found or not form.is_open then
    raise sqlstate 'PT404' using message = 'This form is no longer accepting applications.';
  end if;
  answers := public.validate_form_answers(form.fields, coalesce(p_responses, '{}'::jsonb));

  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtext('apply:' || email));
  select pg_catalog.count(*) into recent from public.applications a
  where pg_catalog.lower(a.applicant_email) = email
    and a.created_at > pg_catalog.now() - interval '1 hour';
  if recent >= 5 then
    raise sqlstate 'PT429' using message = 'Too many applications from this email. Try again later.';
  end if;
  -- Cap how fast one public link can accumulate CVs, scans and AI calls.
  select pg_catalog.count(*) into form_recent from public.applications a
  where a.form_id = form.form_id and a.created_at > pg_catalog.now() - interval '1 hour';
  if form_recent >= 150 then
    raise sqlstate 'PT429' using message = 'This form is receiving many applications right now. Please try again in a little while.';
  end if;

  select * into existing from public.applications a
  where a.job_id = job.job_id and pg_catalog.lower(a.applicant_email) = email for update;
  if found then
    if existing.status <> 'draft' then
      raise sqlstate 'PT409' using message = 'You have already applied for this job with this email.';
    end if;
    update public.applications set applicant_name = person, applicant_phone = phone,
      form_responses = answers, form_id = form.form_id, consent_at = pg_catalog.now(),
      upload_token_hash = public.sha256_hex(token), updated_at = pg_catalog.now()
    where application_id = existing.application_id;
    app_id := existing.application_id;
  else
    app_id := public.new_id('app');
    insert into public.applications (application_id, job_id, job_version, candidate_id,
      form_responses, status, applicant_name, applicant_email, applicant_phone, consent_at,
      upload_token_hash, form_id)
    values (app_id, job.job_id, job.version, null, answers, 'draft', person, email, phone,
      pg_catalog.now(), public.sha256_hex(token), form.form_id);
  end if;

  return pg_catalog.jsonb_build_object('application_id', app_id,
    'upload_path', 'applications/' || app_id || '/' || token || '.pdf');
end;
$$;
revoke all on function public.submit_form_application(text, text, text, text, jsonb, boolean)
  from public, anon, authenticated;
grant execute on function public.submit_form_application(text, text, text, text, jsonb, boolean)
  to anon, authenticated;

create function public.finalize_form_application(p_application_id text, p_upload_path text,
  p_file_name text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  result jsonb;
  has_form boolean;
begin
  result := public.finalize_public_application(p_application_id, p_upload_path, p_file_name);
  select a.form_id is not null into has_form from public.applications a
  where a.application_id = p_application_id;
  if has_form then
    insert into public.application_screenings (application_id) values (p_application_id)
    on conflict (application_id) do nothing;
  end if;
  return result;
end;
$$;
revoke all on function public.finalize_form_application(text, text, text)
  from public, anon, authenticated;
grant execute on function public.finalize_form_application(text, text, text) to anon, authenticated;

-- ---------------------------------------------------------------------------
-- 5. Screening (called by the screen-application Edge Function)
-- ---------------------------------------------------------------------------
-- Claims one queued screening exactly once. Returns the context the function
-- needs, or {"skipped": reason}.
create function public.claim_screening(p_application_id text, p_public boolean)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  app public.applications;
  form public.application_forms;
  job public.jobs;
  scr public.application_screenings;
  cv_path text;
begin
  select * into app from public.applications a where a.application_id = p_application_id;
  if not found or app.form_id is null or app.status = 'draft' then
    return pg_catalog.jsonb_build_object('skipped', 'not_found');
  end if;
  select * into scr from public.application_screenings s
  where s.application_id = p_application_id for update;
  if not found then
    return pg_catalog.jsonb_build_object('skipped', 'not_found');
  end if;
  if p_public and (app.submitted_at is null or app.submitted_at < pg_catalog.now() - interval '30 minutes') then
    return pg_catalog.jsonb_build_object('skipped', 'stale');
  end if;
  if scr.status = 'processing' and scr.started_at > pg_catalog.now() - interval '5 minutes' then
    return pg_catalog.jsonb_build_object('skipped', 'busy');
  end if;
  if scr.status not in ('queued', 'failed', 'processing') then
    return pg_catalog.jsonb_build_object('skipped', scr.status);
  end if;
  if scr.attempts >= 3 then
    update public.application_screenings set status = 'failed',
      error = coalesce(error, 'Too many attempts.') where application_id = p_application_id;
    return pg_catalog.jsonb_build_object('skipped', 'attempts');
  end if;
  -- Global daily ceiling on automated screenings (cost control).
  if (select pg_catalog.count(*) from public.application_screenings s
      where s.started_at > pg_catalog.now() - interval '24 hours') >= 1500 then
    return pg_catalog.jsonb_build_object('skipped', 'daily_cap');
  end if;

  select * into form from public.application_forms f where f.form_id = app.form_id;
  select * into job from public.jobs j where j.job_id = app.job_id;
  select d.storage_object_path into cv_path from public.cv_documents d
  where d.document_id = app.cv_document_id;

  update public.application_screenings set status = 'processing', attempts = attempts + 1,
    started_at = pg_catalog.now(), error = null where application_id = p_application_id;

  return pg_catalog.jsonb_build_object(
    'application_id', app.application_id, 'job_title', job.title, 'cv_path', cv_path,
    'applicant_name', app.applicant_name, 'answers', app.form_responses, 'fields', form.fields, 'screening', form.screening,
    'requirements', coalesce((
      select pg_catalog.jsonb_agg(pg_catalog.jsonb_build_object(
        'requirementId', r.value ->> 'requirementId', 'label', r.value ->> 'label',
        'type', r.value ->> 'type', 'rubric', r.value ->> 'rubric') order by r.position)
      from pg_catalog.jsonb_array_elements(
        case pg_catalog.jsonb_typeof(job.requirements) when 'array' then job.requirements
        else '[]'::jsonb end) with ordinality r(value, position)
    ), '[]'::jsonb));
end;
$$;
revoke all on function public.claim_screening(text, boolean) from public, anon, authenticated;
grant execute on function public.claim_screening(text, boolean) to service_role;

create function public.complete_screening(p_application_id text, p_status text, p_profile jsonb,
  p_findings jsonb, p_rules jsonb, p_score integer, p_model text, p_error text,
  p_text_chars integer)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  app public.applications;
  form public.application_forms;
  v_recommendation text;
  shortlisted boolean := false;
begin
  if p_status not in ('done', 'unreadable', 'failed') then
    raise sqlstate '22023' using message = 'Invalid screening status.';
  end if;
  select * into app from public.applications a
  where a.application_id = p_application_id for update;
  if not found then
    raise sqlstate 'PT404' using message = 'Application not found.';
  end if;
  select * into form from public.application_forms f where f.form_id = app.form_id;

  if p_status = 'done' and p_score is not null then
    v_recommendation := case when p_score >= coalesce((form.screening ->> 'passScore')::integer, 70)
      then 'shortlist' else 'review' end;
  elsif p_status in ('done', 'unreadable') then
    v_recommendation := 'review';
  end if;

  update public.application_screenings set status = p_status, completed_at = pg_catalog.now(),
    profile = p_profile, findings = p_findings, rules = p_rules, score = p_score,
    recommendation = v_recommendation, model = p_model,
    error = pg_catalog.left(p_error, 500), text_chars = p_text_chars
  where application_id = p_application_id;

  -- Advisory shortlist only: never declines, never contacts the applicant, and
  -- only moves applications HR has not touched yet.
  if v_recommendation = 'shortlist'
     and coalesce((form.screening ->> 'autoShortlist')::boolean, true)
     and app.status in ('submitted', 'pendingReview') then
    update public.applications set status = 'approved', shortlist_source = 'ai',
      version = version + 1, updated_at = pg_catalog.now()
    where application_id = p_application_id;
    perform public.write_audit('aiShortlist', 'application', p_application_id, null,
      app.status, 'approved', 'score:' || p_score);
    shortlisted := true;
  end if;
  return pg_catalog.jsonb_build_object('status', p_status, 'score', p_score,
    'recommendation', v_recommendation, 'shortlisted', shortlisted);
end;
$$;
revoke all on function public.complete_screening(text, text, jsonb, jsonb, jsonb, integer, text, text, integer)
  from public, anon, authenticated;
grant execute on function public.complete_screening(text, text, jsonb, jsonb, jsonb, integer, text, text, integer)
  to service_role;

-- HR: list the screenings of one job that still need processing. With
-- p_retry, failed ones are re-queued (attempt counter reset).
create function public.authorize_screening_batch(p_job_id text, p_retry boolean default false)
returns table (application_id text)
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not public.has_job_permission(p_job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this job.';
  end if;
  if p_retry then
    update public.application_screenings s set status = 'queued', attempts = 0, error = null
    from public.applications a
    where a.application_id = s.application_id and a.job_id = p_job_id and s.status = 'failed';
  end if;
  return query
  select s.application_id
  from public.application_screenings s
  join public.applications a on a.application_id = s.application_id
  where a.job_id = p_job_id
    and (s.status in ('queued', 'failed')
      or (s.status = 'processing' and s.started_at < pg_catalog.now() - interval '5 minutes'))
    and s.attempts < 3
  order by a.submitted_at
  limit 10;
end;
$$;
revoke all on function public.authorize_screening_batch(text, boolean) from public, anon, authenticated;
grant execute on function public.authorize_screening_batch(text, boolean) to authenticated;

-- HR: full screening result for one applicant.
create function public.get_application_screening(p_application_id text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  app public.applications;
  scr public.application_screenings;
begin
  select * into app from public.applications a where a.application_id = p_application_id;
  if not found or not public.has_job_permission(app.job_id, 'applications:review') then
    raise sqlstate '42501' using message = 'You do not have access to this application.';
  end if;
  select * into scr from public.application_screenings s where s.application_id = p_application_id;
  if not found then
    return null;
  end if;
  return pg_catalog.jsonb_build_object(
    'status', scr.status, 'score', scr.score, 'recommendation', scr.recommendation,
    'profile', scr.profile, 'findings', coalesce(scr.findings, '[]'::jsonb),
    'rules', coalesce(scr.rules, '[]'::jsonb), 'model', scr.model, 'error', scr.error,
    'completed_at', scr.completed_at, 'attempts', scr.attempts, 'text_chars', scr.text_chars,
    'shortlist_source', app.shortlist_source);
end;
$$;
revoke all on function public.get_application_screening(text) from public, anon, authenticated;
grant execute on function public.get_application_screening(text) to authenticated;

-- ---------------------------------------------------------------------------
-- 6. HR applicant list now carries the screening summary
-- ---------------------------------------------------------------------------
drop function public.list_job_applicants(text, integer);

create function public.list_job_applicants(p_job_id text, p_offset integer default 0)
returns table (application_id text, status text, version integer, applicant_name text,
  applicant_email text, applicant_phone text, form_responses jsonb, submitted_at timestamptz,
  cv_path text, cv_file_name text, cv_size_bytes integer, invitation_status text,
  invitation_closes_at timestamptz, email_state text, attempt_state text,
  earned_units integer, max_units integer, passed boolean, publication_status text,
  screening_status text, match_score integer, recommendation text, shortlist_source text)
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
    scr.status, scr.score, scr.recommendation, a.shortlist_source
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

-- Applications shortlisted by HR record their source for the pipeline chips.
create or replace function public.decide_application(p_application_id text, p_action text,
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
    shortlist_source = case when p_action = 'shortlist' then 'hr' else shortlist_source end,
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

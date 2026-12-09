-- Expose what applicants need to read. The internal review rubric and any
-- additional properties stored in the requirements JSON stay out of this API.
create or replace function public.lookup_published_job(p_job_id text)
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
    'requirements', coalesce((
      select pg_catalog.jsonb_agg(
        pg_catalog.jsonb_build_object('label', r.value->>'label', 'type', r.value->>'type')
        order by r.position
      )
      from pg_catalog.jsonb_array_elements(
        case pg_catalog.jsonb_typeof(j.requirements)
          when 'array' then j.requirements else '[]'::jsonb
        end
      ) with ordinality r(value, position)
      where pg_catalog.jsonb_typeof(r.value->'label') = 'string'
        and r.value->>'type' in ('required', 'preferred')
    ), '[]'::jsonb),
    'application_deadline_utc', j.application_deadline_utc,
    'status', j.status,
    'version', j.version
  )
  from public.jobs j
  where j.job_id = p_job_id
    and j.status = 'published'
    and j.application_deadline_utc > pg_catalog.now();
$$;

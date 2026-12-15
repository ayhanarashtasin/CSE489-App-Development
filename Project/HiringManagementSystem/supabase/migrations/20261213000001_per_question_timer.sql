-- Additive per-question countdown timer setting inside assessments.proctoring_config
-- (`question_seconds`: 0 = disabled, or 10..300 seconds per question, default 45).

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
  q_sec integer := coalesce((raw ->> 'question_seconds')::integer, 45);
begin
  if switches < 0 or switches > 10 then
    raise sqlstate '22023' using message = 'App-switch warning limit must be between 0 and 10.';
  end if;
  if q_sec <> 0 and (q_sec < 10 or q_sec > 300) then
    raise sqlstate '22023' using message = 'Per-question timer must be 0 (off) or between 10 and 300 seconds.';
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
    'auto_submit_on_violation', auto_sub,
    'question_seconds', q_sec
  );
end;
$$;
revoke all on function public.normalize_proctoring_config(jsonb) from public, anon, authenticated;

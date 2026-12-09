-- Removes the synthetic data created by the live smoke tests (companies named
-- "ZZ Smoke Test Co", users zz-smoke-*). Run against the linked project with:
--   npx supabase db query --remote --file tool/cleanup_live_smoke.sql --yes
-- CV files in Storage (bucket cv-documents, folders applications/app_*) cannot be
-- deleted with SQL; remove them in Dashboard -> Storage if you want them gone.
begin;
delete from public.audit_events where
     (target_type = 'application' and target_id in (select application_id from public.applications where applicant_email like 'zz-smoke-applicant-%'))
  or (target_type = 'form' and target_id in (select form_id from public.application_forms where job_id like 'job_zzsmoke_%'))
  or (target_type = 'organization' and target_id in (select organization_id from public.organizations where name = 'ZZ Smoke Test Co'))
  or (target_type = 'job' and target_id like 'job_zzsmoke_%');
delete from public.applications where applicant_email like 'zz-smoke-applicant-%';
delete from public.organizations where name = 'ZZ Smoke Test Co';
delete from public.idempotency_ledger where actor_id in (select id from auth.users where email like 'zz-smoke-hr-%');
delete from auth.users where email like 'zz-smoke-hr-%';
commit;

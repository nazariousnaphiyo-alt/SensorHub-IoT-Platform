drop policy if exists "org members can request enabled project analysis" on public.analysis_jobs;
create policy "org members can request enabled project analysis"
on public.analysis_jobs for insert to authenticated
with check (
  requested_by = (select auth.uid())
  and (select private.is_org_member(analysis_jobs.organization_id))
  and exists (
    select 1 from public.projects p
    where p.id = analysis_jobs.project_id
      and p.organization_id = analysis_jobs.organization_id
      and p.analysis_enabled = true
  )
  and (
    analysis_jobs.device_id is null
    or exists (
      select 1 from public.devices d
      where d.id = analysis_jobs.device_id
        and d.organization_id = analysis_jobs.organization_id
        and d.project_id = analysis_jobs.project_id
    )
  )
);

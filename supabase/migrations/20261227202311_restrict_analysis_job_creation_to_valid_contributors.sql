drop policy if exists "org members can request enabled project analysis" on public.analysis_jobs;
create policy "workspace contributors can request enabled project analysis"
on public.analysis_jobs for insert to authenticated
with check (
  requested_by = (select auth.uid())
  and status = 'queued'
  and device_id is not null
  and (select private.is_org_member(analysis_jobs.organization_id))
  and (
    (select private.is_platform_admin())
    or exists (
      select 1 from public.organization_members m
      where m.organization_id = analysis_jobs.organization_id
        and m.user_id = (select auth.uid())
        and m.role in ('owner','admin','member')
    )
  )
  and exists (
    select 1 from public.projects p
    where p.id = analysis_jobs.project_id
      and p.organization_id = analysis_jobs.organization_id
      and p.analysis_enabled = true
  )
  and exists (
    select 1 from public.devices d
    where d.id = analysis_jobs.device_id
      and d.organization_id = analysis_jobs.organization_id
      and d.project_id = analysis_jobs.project_id
  )
);

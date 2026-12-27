-- Project-scoped asynchronous analysis job queue and derived results.
create table public.analysis_jobs(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 device_id uuid references public.devices(id) on delete set null,
 requested_by uuid references auth.users(id) on delete set null,
 modules jsonb not null default '[]'::jsonb,
 parameters jsonb not null default '{}'::jsonb,
 time_window_start timestamptz,
 time_window_end timestamptz,
 status text not null default 'queued' check(status in ('queued','running','completed','failed','cancelled')),
 algorithm_version text,
 error_message text,
 requested_at timestamptz not null default now(),
 started_at timestamptz,
 completed_at timestamptz
);
create table public.analysis_results(
 id uuid primary key default gen_random_uuid(),
 job_id uuid not null references public.analysis_jobs(id) on delete cascade,
 organization_id uuid not null references public.organizations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 device_id uuid references public.devices(id) on delete set null,
 module text not null,
 result jsonb not null default '{}'::jsonb,
 summary text,
 generated_at timestamptz not null default now()
);
create index analysis_jobs_project_time_idx on public.analysis_jobs(project_id,requested_at desc);
create index analysis_jobs_status_idx on public.analysis_jobs(status,requested_at);
create index analysis_results_project_time_idx on public.analysis_results(project_id,generated_at desc);
create index analysis_results_device_time_idx on public.analysis_results(device_id,generated_at desc);
alter table public.analysis_jobs enable row level security;
alter table public.analysis_results enable row level security;
create policy "org members can view analysis jobs" on public.analysis_jobs for select to authenticated using((select private.is_org_member(organization_id)));
create policy "org members can request enabled project analysis" on public.analysis_jobs for insert to authenticated with check(requested_by=(select auth.uid()) and (select private.is_org_member(organization_id)) and exists(select 1 from public.projects p where p.id=project_id and p.organization_id=organization_id and p.analysis_enabled=true));
create policy "org members can view analysis results" on public.analysis_results for select to authenticated using((select private.is_org_member(organization_id)));
create or replace function private.check_analysis_job_tenant() returns trigger language plpgsql set search_path='' as $$
begin
 if not exists(select 1 from public.projects p where p.id=new.project_id and p.organization_id=new.organization_id and p.analysis_enabled=true) then
  raise exception 'Analysis job must target an analysis-enabled project in the same organization';
 end if;
 if new.device_id is not null and not exists(select 1 from public.devices d where d.id=new.device_id and d.organization_id=new.organization_id and d.project_id=new.project_id) then
  raise exception 'Analysis device must belong to the same project and organization';
 end if;
 return new;
end; $$;
create trigger analysis_job_tenant_check before insert or update of project_id,organization_id,device_id on public.analysis_jobs for each row execute function private.check_analysis_job_tenant();
grant select,insert on public.analysis_jobs to authenticated;
grant select on public.analysis_results to authenticated;

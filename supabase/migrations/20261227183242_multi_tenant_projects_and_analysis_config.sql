-- Multi-tenant organisations, projects and per-project analysis settings.
create table public.organizations(
 id uuid primary key default gen_random_uuid(),
 name text not null,
 slug text not null unique,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now()
);
create index organizations_created_by_idx on public.organizations(created_by);
create table public.organization_members(
 organization_id uuid not null references public.organizations(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 role text not null default 'member' check(role in ('owner','admin','member','viewer')),
 created_at timestamptz not null default now(),
 primary key(organization_id,user_id)
);
create index organization_members_user_idx on public.organization_members(user_id);
create table public.projects(
 id uuid primary key default gen_random_uuid(),
 organization_id uuid not null references public.organizations(id) on delete cascade,
 name text not null,
 description text,
 analysis_enabled boolean not null default false,
 analysis_config jsonb not null default '{"modules":[]}'::jsonb,
 dashboard_config jsonb not null default '{"layout":"auto","widgets":["latest_values","history","device_health"]}'::jsonb,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create index projects_org_idx on public.projects(organization_id);
alter table public.devices add column organization_id uuid references public.organizations(id) on delete cascade;
alter table public.devices add column project_id uuid references public.projects(id) on delete set null;
alter table public.devices add column dashboard_config jsonb not null default '{"widgets":["latest_values","history","device_health"]}'::jsonb;
alter table public.devices add column metadata jsonb not null default '{}'::jsonb;
alter table public.sensor_readings add column metrics jsonb not null default '{}'::jsonb;
create index devices_org_idx on public.devices(organization_id);
create index devices_project_idx on public.devices(project_id);

create or replace function private.is_org_member(org_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.organization_members m where m.organization_id=org_id and m.user_id=(select auth.uid()));
$$;
create or replace function private.is_org_admin(org_id uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select 1 from public.organization_members m where m.organization_id=org_id and m.user_id=(select auth.uid()) and m.role in ('owner','admin'));
$$;
alter table public.organizations enable row level security;\nalter table public.organization_members enable row level security;\nalter table public.projects enable row level security;\ncreate policy "authenticated users can create organizations" on public.organizations for insert to authenticated with check(created_by=(select auth.uid()));
create policy "org members can view organizations" on public.organizations for select to authenticated using((select private.is_org_member(id)));
create policy "org admins can update organizations" on public.organizations for update to authenticated using((select private.is_org_admin(id))) with check((select private.is_org_admin(id)));
create policy "members can view memberships" on public.organization_members for select to authenticated using((select private.is_org_member(organization_id)));
create policy "org admins can add memberships" on public.organization_members for insert to authenticated with check(((user_id=(select auth.uid())) and exists(select 1 from public.organizations o where o.id=organization_id and o.created_by=(select auth.uid()))) or (select private.is_org_admin(organization_id)));
create policy "org admins can update memberships" on public.organization_members for update to authenticated using((select private.is_org_admin(organization_id))) with check((select private.is_org_admin(organization_id)));
create policy "org admins can remove memberships" on public.organization_members for delete to authenticated using((select private.is_org_admin(organization_id)));
create policy "org members can view projects" on public.projects for select to authenticated using((select private.is_org_member(organization_id)));
create policy "org admins can create projects" on public.projects for insert to authenticated with check((select private.is_org_admin(organization_id)));
create policy "org admins can update projects" on public.projects for update to authenticated using((select private.is_org_admin(organization_id))) with check((select private.is_org_admin(organization_id)));
create policy "org admins can delete projects" on public.projects for delete to authenticated using((select private.is_org_admin(organization_id)));
drop policy if exists "owners manage devices" on public.devices;
drop policy if exists "owners read device readings" on public.sensor_readings;
create policy "legacy owners manage unassigned devices" on public.devices for all to authenticated using(organization_id is null and owner_id=(select auth.uid())) with check(organization_id is null and owner_id=(select auth.uid()));
create policy "org members can view org devices" on public.devices for select to authenticated using(organization_id is not null and (select private.is_org_member(organization_id)));
create policy "org admins can insert devices" on public.devices for insert to authenticated with check(organization_id is not null and (select private.is_org_admin(organization_id)));
create policy "org admins can update devices" on public.devices for update to authenticated using(organization_id is not null and (select private.is_org_admin(organization_id))) with check(organization_id is not null and (select private.is_org_admin(organization_id)));
create policy "org admins can delete devices" on public.devices for delete to authenticated using(organization_id is not null and (select private.is_org_admin(organization_id)));
create policy "legacy owners read unassigned device readings" on public.sensor_readings for select to authenticated using(exists(select 1 from public.devices d where d.id=sensor_readings.device_id and d.organization_id is null and d.owner_id=(select auth.uid())));
create policy "org members can read org device readings" on public.sensor_readings for select to authenticated using(exists(select 1 from public.devices d where d.id=sensor_readings.device_id and d.organization_id is not null and (select private.is_org_member(d.organization_id))));

create or replace function private.check_device_project_tenant() returns trigger language plpgsql set search_path='' as $$
begin
 if new.project_id is not null and not exists(select 1 from public.projects p where p.id=new.project_id and p.organization_id=new.organization_id) then
  raise exception 'Device project must belong to the same organization';
 end if;
 return new;
end; $$;
create trigger devices_project_tenant_check before insert or update of project_id,organization_id on public.devices for each row execute function private.check_device_project_tenant();
grant select,insert,update,delete on public.organizations,public.organization_members,public.projects,public.devices to authenticated;
grant select on public.sensor_readings to authenticated;

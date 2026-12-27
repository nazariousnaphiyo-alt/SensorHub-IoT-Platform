-- Remove obsolete legacy access paths. The deployment currently has no unassigned legacy devices/readings.
drop policy if exists "legacy owners manage unassigned devices" on public.devices;
drop policy if exists "legacy owners read unassigned device readings" on public.sensor_readings;

-- Keep workspace identity visible to its own members after a grant expires, while preserving tenant isolation.
drop policy if exists "org members can view organizations" on public.organizations;
drop policy if exists "members can view their own workspace identity after expiry" on public.organizations;
create policy "workspace members and platform admins can view organizations"
on public.organizations for select to authenticated
using (
  (select private.is_platform_admin())
  or exists (
    select 1 from public.organization_members m
    where m.organization_id = organizations.id
      and m.user_id = (select auth.uid())
  )
);

-- Split grant administration into write-only policies so SELECT is covered by one combined read policy.
drop policy if exists "platform admins manage grants" on public.organization_access_grants;
drop policy if exists "members can view own organization grant history" on public.organization_access_grants;
create policy "platform admins can create grants"
on public.organization_access_grants for insert to authenticated
with check ((select private.is_platform_admin()));
create policy "platform admins can update grants"
on public.organization_access_grants for update to authenticated
using ((select private.is_platform_admin()))
with check ((select private.is_platform_admin()));
create policy "platform admins can delete grants"
on public.organization_access_grants for delete to authenticated
using ((select private.is_platform_admin()));
create policy "members and platform admins can view grant history"
on public.organization_access_grants for select to authenticated
using (
  (select private.is_platform_admin())
  or exists (
    select 1 from public.organization_members m
    where m.organization_id = organization_access_grants.organization_id
      and m.user_id = (select auth.uid())
  )
);

-- Cover foreign-key lookups identified by the database advisor.
create index if not exists analysis_jobs_device_id_idx on public.analysis_jobs(device_id);
create index if not exists analysis_jobs_organization_id_idx on public.analysis_jobs(organization_id);
create index if not exists analysis_jobs_requested_by_idx on public.analysis_jobs(requested_by);
create index if not exists analysis_results_job_id_idx on public.analysis_results(job_id);
create index if not exists analysis_results_organization_id_idx on public.analysis_results(organization_id);
create index if not exists organization_access_grants_granted_by_idx on public.organization_access_grants(granted_by);
create index if not exists organization_access_grants_revoked_by_idx on public.organization_access_grants(revoked_by);
create index if not exists platform_admins_created_by_idx on public.platform_admins(created_by);

-- Authorized workspace administrators can list existing members without exposing auth.users directly.
create or replace function private.list_org_members(p_organization_id uuid)
returns table(user_id uuid, email text, role text, created_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_org_admin(p_organization_id) then
    raise exception 'Not authorized to manage this workspace';
  end if;
  return query
    select m.user_id, u.email::text, m.role::text, m.created_at
    from public.organization_members m
    join auth.users u on u.id = m.user_id
    where m.organization_id = p_organization_id
    order by case m.role when 'owner' then 0 when 'admin' then 1 else 2 end, u.email;
end;
$$;

create or replace function public.list_org_members(p_organization_id uuid)
returns table(user_id uuid, email text, role text, created_at timestamptz)
language sql
stable
security invoker
set search_path = ''
as $$
  select * from private.list_org_members(p_organization_id);
$$;
revoke all on function public.list_org_members(uuid) from public, anon;
grant execute on function public.list_org_members(uuid) to authenticated;

-- Add a previously registered, email-confirmed user to a workspace.
create or replace function private.add_org_member_by_email(p_organization_id uuid, p_email text, p_role text default 'member')
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  target_user_id uuid;
  result_user_id uuid;
begin
  if not private.is_org_admin(p_organization_id) then
    raise exception 'Not authorized to manage this workspace';
  end if;
  if p_role not in ('admin','member','viewer') then
    raise exception 'Role must be admin, member, or viewer';
  end if;
  select id into target_user_id
  from auth.users
  where lower(email) = lower(trim(p_email))
    and email_confirmed_at is not null
  limit 1;
  if target_user_id is null then
    raise exception 'No confirmed SensorHub account exists for that email. Ask the person to register and confirm first.';
  end if;
  insert into public.organization_members(organization_id,user_id,role)
  values (p_organization_id,target_user_id,p_role)
  on conflict (organization_id,user_id)
  do update set role = excluded.role
  returning user_id into result_user_id;
  return result_user_id;
end;
$$;

create or replace function public.add_org_member_by_email(p_organization_id uuid, p_email text, p_role text default 'member')
returns uuid
language sql
security invoker
set search_path = ''
as $$
  select private.add_org_member_by_email(p_organization_id,p_email,p_role);
$$;
revoke all on function public.add_org_member_by_email(uuid,text,text) from public, anon;
grant execute on function public.add_org_member_by_email(uuid,text,text) to authenticated;

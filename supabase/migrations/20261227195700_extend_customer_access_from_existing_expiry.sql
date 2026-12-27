-- Schedule renewals from the current expiry rather than shortening an existing grant.
create or replace function private.admin_extend_customer_access(
 p_organization_id uuid,p_duration_hours integer default 24,p_note text default null
) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_admin uuid:=auth.uid();v_start timestamptz;v_expiry timestamptz;
begin
 if v_admin is null or not private.is_platform_admin() then raise exception 'Platform administrator required' using errcode='42501'; end if;
 if p_duration_hours<1 or p_duration_hours>8760 then raise exception 'Duration must be between 1 hour and 365 days'; end if;
 select greatest(pg_catalog.now(),coalesce(max(g.expires_at),pg_catalog.now())) into v_start
 from public.organization_access_grants g
 where g.organization_id=p_organization_id and g.revoked_at is null and g.expires_at>pg_catalog.now();
 v_expiry:=v_start+make_interval(hours=>p_duration_hours);
 insert into public.organization_access_grants(organization_id,starts_at,expires_at,granted_by,note)
 values(p_organization_id,v_start,v_expiry,v_admin,p_note);
 return jsonb_build_object('organization_id',p_organization_id,'starts_at',v_start,'expires_at',v_expiry);
end; $$;

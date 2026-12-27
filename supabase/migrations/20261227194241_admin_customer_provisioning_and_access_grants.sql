-- Administrator-only customer provisioning and time-limited access extension.
create or replace function public.admin_create_customer(p_email text,p_organization_name text,p_duration_hours integer default 24,p_note text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_admin uuid:=auth.uid();v_user uuid;v_org uuid;v_slug text;
begin
 if v_admin is null or not private.is_platform_admin() then raise exception 'Platform administrator required' using errcode='42501'; end if;
 if p_duration_hours<1 or p_duration_hours>8760 then raise exception 'Duration must be between 1 hour and 365 days'; end if;
 select id into v_user from auth.users where lower(email)=lower(trim(p_email)) limit 1;
 if v_user is null then raise exception 'No registered customer account found for that email. Ask the customer to sign up first.'; end if;
 v_slug:=regexp_replace(lower(trim(p_organization_name)),'[^a-z0-9]+','-','g')||'-'||substr(gen_random_uuid()::text,1,8);
 insert into public.organizations(name,slug,created_by) values(trim(p_organization_name),v_slug,v_admin) returning id into v_org;
 insert into public.organization_members(organization_id,user_id,role) values(v_org,v_user,'owner');
 insert into public.organization_access_grants(organization_id,starts_at,expires_at,granted_by,note) values(v_org,now(),now()+make_interval(hours=>p_duration_hours),v_admin,p_note);
 return jsonb_build_object('organization_id',v_org,'customer_user_id',v_user,'expires_at',now()+make_interval(hours=>p_duration_hours));
end; $$;
create or replace function public.admin_extend_customer_access(p_organization_id uuid,p_duration_hours integer default 24,p_note text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_admin uuid:=auth.uid();v_expiry timestamptz;
begin
 if v_admin is null or not private.is_platform_admin() then raise exception 'Platform administrator required' using errcode='42501'; end if;
 if p_duration_hours<1 or p_duration_hours>8760 then raise exception 'Duration must be between 1 hour and 365 days'; end if;
 insert into public.organization_access_grants(organization_id,starts_at,expires_at,granted_by,note) values(p_organization_id,now(),now()+make_interval(hours=>p_duration_hours),v_admin,p_note) returning expires_at into v_expiry;
 return jsonb_build_object('organization_id',p_organization_id,'expires_at',v_expiry);
end; $$;
revoke all on function public.admin_create_customer(text,text,integer,text) from public,anon;
revoke all on function public.admin_extend_customer_access(uuid,integer,text) from public,anon;
grant execute on function public.admin_create_customer(text,text,integer,text) to authenticated;
grant execute on function public.admin_extend_customer_access(uuid,integer,text) to authenticated;

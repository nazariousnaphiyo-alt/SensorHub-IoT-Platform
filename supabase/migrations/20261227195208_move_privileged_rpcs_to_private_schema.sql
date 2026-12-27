-- Move privileged implementations out of exposed public schema; keep SECURITY INVOKER PostgREST wrappers.
create or replace function private.ingest_sensor_reading_secure(p_device_key text,p_temperature numeric default null,p_humidity numeric default null,p_pressure numeric default null,p_battery_voltage numeric default null,p_signal_strength integer default null,p_payload jsonb default '{}'::jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_device_id uuid;v_payload jsonb:=coalesce(p_payload,'{}'::jsonb);
begin
 if p_device_key is null or length(p_device_key)<24 then raise exception 'Invalid device key' using errcode='28000'; end if;
 if pg_catalog.jsonb_typeof(v_payload)<>'object' or pg_catalog.octet_length(v_payload::text)>16384 then raise exception 'Payload must be a JSON object no larger than 16 KB'; end if;
 select d.id into v_device_id from public.devices d where d.api_key_hash=pg_catalog.encode(extensions.digest(p_device_key,'sha256'),'hex') and d.is_active=true;
 if v_device_id is null then raise exception 'Unknown or inactive device' using errcode='28000'; end if;
 insert into public.sensor_readings(device_id,temperature,humidity,pressure,battery_voltage,signal_strength,payload,metrics) values(v_device_id,p_temperature,p_humidity,p_pressure,p_battery_voltage,p_signal_strength,v_payload,v_payload);
 update public.devices set last_seen_at=pg_catalog.now() where id=v_device_id;
 return pg_catalog.jsonb_build_object('success',true,'device_id',v_device_id);
end; $$;
create or replace function public.ingest_sensor_reading(p_device_key text,p_temperature numeric default null,p_humidity numeric default null,p_pressure numeric default null,p_battery_voltage numeric default null,p_signal_strength integer default null,p_payload jsonb default '{}'::jsonb) returns jsonb language sql security invoker set search_path='' as $$ select private.ingest_sensor_reading_secure(p_device_key,p_temperature,p_humidity,p_pressure,p_battery_voltage,p_signal_strength,p_payload); $$;
create or replace function private.admin_create_customer(p_email text,p_organization_name text,p_duration_hours integer default 24,p_note text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_admin uuid:=auth.uid();v_user uuid;v_org uuid;v_slug text;
begin
 if v_admin is null or not private.is_platform_admin() then raise exception 'Platform administrator required' using errcode='42501'; end if;
 if p_duration_hours<1 or p_duration_hours>8760 then raise exception 'Duration must be between 1 hour and 365 days'; end if;
 if nullif(trim(p_email),'') is null or nullif(trim(p_organization_name),'') is null then raise exception 'Customer email and organisation name are required'; end if;
 select id into v_user from auth.users where lower(email)=lower(trim(p_email)) limit 1;
 if v_user is null then raise exception 'Customer must register and confirm their account first'; end if;
 v_slug:=regexp_replace(lower(trim(p_organization_name)),'[^a-z0-9]+','-','g')||'-'||substr(gen_random_uuid()::text,1,8);
 insert into public.organizations(name,slug,created_by) values(trim(p_organization_name),v_slug,v_admin) returning id into v_org;
 insert into public.organization_members(organization_id,user_id,role) values(v_org,v_user,'owner');
 insert into public.organization_access_grants(organization_id,starts_at,expires_at,granted_by,note) values(v_org,now(),now()+make_interval(hours=>p_duration_hours),v_admin,p_note);
 return jsonb_build_object('organization_id',v_org,'customer_user_id',v_user,'expires_at',now()+make_interval(hours=>p_duration_hours));
end; $$;
create or replace function private.admin_extend_customer_access(p_organization_id uuid,p_duration_hours integer default 24,p_note text default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare v_admin uuid:=auth.uid();v_expiry timestamptz;
begin
 if v_admin is null or not private.is_platform_admin() then raise exception 'Platform administrator required' using errcode='42501'; end if;
 if p_duration_hours<1 or p_duration_hours>8760 then raise exception 'Duration must be between 1 hour and 365 days'; end if;
 insert into public.organization_access_grants(organization_id,starts_at,expires_at,granted_by,note) values(p_organization_id,now(),now()+make_interval(hours=>p_duration_hours),v_admin,p_note) returning expires_at into v_expiry;
 return jsonb_build_object('organization_id',p_organization_id,'expires_at',v_expiry);
end; $$;
create or replace function public.admin_create_customer(p_email text,p_organization_name text,p_duration_hours integer default 24,p_note text default null) returns jsonb language sql security invoker set search_path='' as $$ select private.admin_create_customer(p_email,p_organization_name,p_duration_hours,p_note); $$;
create or replace function public.admin_extend_customer_access(p_organization_id uuid,p_duration_hours integer default 24,p_note text default null) returns jsonb language sql security invoker set search_path='' as $$ select private.admin_extend_customer_access(p_organization_id,p_duration_hours,p_note); $$;
revoke all on function public.ingest_sensor_reading(text,numeric,numeric,numeric,numeric,integer,jsonb) from public,authenticated;
revoke all on function private.ingest_sensor_reading_secure(text,numeric,numeric,numeric,numeric,integer,jsonb) from public,authenticated;
grant usage on schema private to anon,authenticated;
grant execute on function private.ingest_sensor_reading_secure(text,numeric,numeric,numeric,numeric,integer,jsonb) to anon;
grant execute on function public.ingest_sensor_reading(text,numeric,numeric,numeric,numeric,integer,jsonb) to anon;
revoke all on function public.admin_create_customer(text,text,integer,text) from public,anon;
revoke all on function public.admin_extend_customer_access(uuid,integer,text) from public,anon;
revoke all on function private.admin_create_customer(text,text,integer,text) from public,anon;
revoke all on function private.admin_extend_customer_access(uuid,integer,text) from public,anon;
grant execute on function private.admin_create_customer(text,text,integer,text) to authenticated;
grant execute on function private.admin_extend_customer_access(uuid,integer,text) to authenticated;
grant execute on function public.admin_create_customer(text,text,integer,text) to authenticated;
grant execute on function public.admin_extend_customer_access(uuid,integer,text) to authenticated;

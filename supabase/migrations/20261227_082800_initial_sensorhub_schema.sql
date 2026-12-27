-- Initial SensorHub device registry and raw readings.
create extension if not exists pgcrypto with schema extensions;
create schema if not exists private;

create table public.devices(
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 name text not null,
 device_type text not null default 'ESP32',
 location text,
 api_key_hash text not null unique,
 temperature_warning numeric default 37.5,
 humidity_warning numeric default 70,
 is_active boolean not null default true,
 last_seen_at timestamptz,
 created_at timestamptz not null default now()
);
create table public.sensor_readings(
 id bigint generated always as identity primary key,
 device_id uuid not null references public.devices(id) on delete cascade,
 temperature numeric,
 humidity numeric,
 pressure numeric,
 battery_voltage numeric,
 signal_strength integer,
 payload jsonb not null default '{}'::jsonb,
 recorded_at timestamptz not null default now()
);
create index devices_owner_idx on public.devices(owner_id);
create index sensor_readings_device_recorded_idx on public.sensor_readings(device_id,recorded_at desc);
alter table public.devices enable row level security;
alter table public.sensor_readings enable row level security;
create policy "owners manage devices" on public.devices for all to authenticated using(owner_id=(select auth.uid())) with check(owner_id=(select auth.uid()));
create policy "owners read device readings" on public.sensor_readings for select to authenticated using(exists(select 1 from public.devices d where d.id=sensor_readings.device_id and d.owner_id=(select auth.uid())));
create or replace function public.ingest_sensor_reading(
 p_device_key text,p_temperature numeric default null,p_humidity numeric default null,
 p_pressure numeric default null,p_battery_voltage numeric default null,
 p_signal_strength integer default null,p_payload jsonb default '{}'::jsonb
) returns jsonb language plpgsql security definer set search_path='public','extensions' as $$
declare v_device_id uuid;
begin
 if p_device_key is null or length(p_device_key)<24 then raise exception 'Invalid device key' using errcode='28000'; end if;
 select id into v_device_id from public.devices where api_key_hash=encode(extensions.digest(p_device_key,'sha256'),'hex') and is_active=true;
 if v_device_id is null then raise exception 'Unknown or inactive device' using errcode='28000'; end if;
 insert into public.sensor_readings(device_id,temperature,humidity,pressure,battery_voltage,signal_strength,payload)
 values(v_device_id,p_temperature,p_humidity,p_pressure,p_battery_voltage,p_signal_strength,coalesce(p_payload,'{}'::jsonb));
 update public.devices set last_seen_at=now() where id=v_device_id;
 return jsonb_build_object('success',true,'device_id',v_device_id);
end; $$;
grant select,insert,update,delete on public.devices to authenticated;
grant select on public.sensor_readings to authenticated;
grant execute on function public.ingest_sensor_reading(text,numeric,numeric,numeric,numeric,integer,jsonb) to anon;

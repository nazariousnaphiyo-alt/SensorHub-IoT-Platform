create or replace function private.ingest_sensor_reading_secure(
  p_device_key text,
  p_temperature numeric default null,
  p_humidity numeric default null,
  p_pressure numeric default null,
  p_battery_voltage numeric default null,
  p_signal_strength integer default null,
  p_payload jsonb default '{}'::jsonb
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_device_id uuid;
  v_payload jsonb := coalesce(p_payload, '{}'::jsonb);
  v_recent_count integer;
begin
  if p_device_key is null or length(p_device_key) < 24 then
    raise exception 'Invalid device key' using errcode='28000';
  end if;
  if pg_catalog.jsonb_typeof(v_payload) <> 'object'
     or pg_catalog.octet_length(v_payload::text) > 16384 then
    raise exception 'Payload must be a JSON object no larger than 16 KB';
  end if;
  select d.id into v_device_id
  from public.devices d
  where d.api_key_hash = pg_catalog.encode(extensions.digest(p_device_key, 'sha256'), 'hex')
    and d.is_active = true;
  if v_device_id is null then
    raise exception 'Unknown or inactive device' using errcode='28000';
  end if;

  -- Serialize ingestion per device so concurrent requests cannot trivially bypass the cap.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(v_device_id::text, 0));
  select count(*)::integer into v_recent_count
  from public.sensor_readings
  where device_id = v_device_id
    and recorded_at >= pg_catalog.now() - interval '1 minute';
  if v_recent_count >= 300 then
    raise exception 'Device ingestion rate limit exceeded (300 readings per minute)' using errcode='P0001';
  end if;

  insert into public.sensor_readings(
    device_id, temperature, humidity, pressure, battery_voltage,
    signal_strength, payload, metrics
  ) values (
    v_device_id, p_temperature, p_humidity, p_pressure, p_battery_voltage,
    p_signal_strength, v_payload, v_payload
  );
  update public.devices set last_seen_at = pg_catalog.now() where id = v_device_id;
  return pg_catalog.jsonb_build_object('success', true, 'device_id', v_device_id);
end;
$function$;

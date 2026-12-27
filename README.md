# SensorHub IoT Platform

A multi-tenant IoT monitoring platform for connected sensors and embedded systems. The web application is deployed on Vercel and uses Supabase Auth, Postgres, Row Level Security and Edge Functions.

**Live application:** https://sensorhub-neon.vercel.app

## Implemented platform features

- Email/password registration and sign-in, including self-service password recovery.
- Separate customer workspaces with database-enforced tenant isolation.
- Time-limited customer access grants; expired access is denied by RLS, not just hidden in the UI.
- Platform administrator dashboard for customer provisioning and access renewal.
- Workspace owner/admin/member/viewer roles, including adding existing confirmed accounts and changing/removing memberships.
- Project creation, editing and deletion.
- Optional per-project analysis with selectable modules.
- Device registration, individual dashboards, latest readings, history and CSV export.
- Custom JSON sensor metrics displayed and exported.
- Device-key rotation and device pause/resume controls.
- Device ingestion API with SHA-256 device-key verification, payload size validation and a per-device rate cap.
- Server-side analysis worker for queued jobs; results are stored separately from raw sensor readings.

## Supported integration paths

- **ESP32 / ESP8266:** HTTPS sender template in `firmware/esp32/sensorhub_sender.ino`.
- **Arduino Nano / Uno:** serial JSON output plus the Linux/Raspberry Pi gateway in `firmware/gateway/serial_gateway.py`.
- **Raspberry Pi:** Python sender example in `firmware/raspberry_pi/sensorhub_client.py`.
- **Ethernet and cellular:** use the same HTTPS ingestion RPC contract. A board-specific sender still needs to be adapted to the chosen Ethernet/GSM modem.

The code-paste assistant uses source heuristics and provides integration templates. It does not safely rewrite arbitrary user sketches automatically. Review, merge, compile and test the generated adapter. Keep all safety-critical control local to the device.

## Ingestion contract

POST to:

`https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading`

Example JSON body:

```json
{
  "p_device_key": "DEVICE_KEY",
  "p_temperature": 24.8,
  "p_humidity": 55.1,
  "p_pressure": 1008.4,
  "p_battery_voltage": 3.9,
  "p_signal_strength": -62,
  "p_payload": { "co2_ppm": 640, "sensor_status": "ok" }
}
```

Headers: `Content-Type: application/json`, `apikey: SUPABASE_PUBLISHABLE_KEY`, and `Authorization: Bearer SUPABASE_PUBLISHABLE_KEY` for device ingestion.

## Analysis

The Edge Function `analysis-runner` validates the signed-in requester and project access before processing. It supports descriptive stability statistics, linear trend slopes, 3σ anomaly flags, rolling averages, aligned-channel correlations and summary reports. It processes up to 5,000 readings per job and saves derived results separately.

Analysis is advisory. It is not a validated clinical alarm, medical-device control or substitute for local safety logic.

## Device trial protocol

Use the [device trial checklist](docs/DEVICE_TRIAL_CHECKLIST.md) to verify ESP32/ESP8266, Arduino serial gateway, Raspberry Pi, key rotation, device pause/resume, tenant isolation and analysis using non-clinical bench data.

## Before external or commercial deployment

- Enable Supabase leaked-password protection in Auth security settings.
- Configure and test the Supabase password-recovery redirect and email delivery settings.
- Replace the ESP32 sample's bench-only TLS setting with CA certificate validation before deployment outside a controlled test bench.
- Test real hardware transmission, reconnect behavior, key rotation and the 300-readings/minute limit.
- Run multi-tenant access tests with separate customer accounts and expired grants.
- Perform security, load and backup/restore testing.

These remaining checks are intentionally separated from code implementation. A successful web deployment does not prove physical hardware reliability or medical-device safety.

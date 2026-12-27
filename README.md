# SensorHub IoT Platform

Multi-tenant IoT monitoring for ESP32/ESP8266, Arduino through a serial/network gateway, Raspberry Pi, Ethernet and cellular nodes.

**Live app:** https://sensorhub-neon.vercel.app

## Customer access
1. Customer registers and confirms email.
2. Administrator provisions a workspace using the registered email.
3. Select an access duration (12/24/48 hours, 7 days, 30 days, up to one year). Countdown starts immediately.
4. Admin can renew. Expired customer access is denied by database RLS while data is retained.
5. Admin account is separate and not time limited. Initial admin: nazariousnaphiyo@gmail.com.

## Hardware integration
- ESP32/ESP8266: firmware/esp32/sensorhub_sender.ino
- Arduino Nano/Uno: emit JSON lines over Serial and run firmware/gateway/serial_gateway.py on a Raspberry Pi/Linux host.
- Raspberry Pi: firmware/raspberry_pi/sensorhub_client.py
- Ethernet and cellular nodes use the same HTTPS ingestion contract.

Pasting code is a guided adapter workflow, not arbitrary source-code rewriting. Review, merge, compile and test. Keep safety-critical control local.

## Ingestion
POST https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading
JSON: {"p_device_key":"DEVICE_KEY","p_temperature":24.8,"p_humidity":55.1,"p_payload":{"co2_ppm":640}}
Headers: Content-Type: application/json, apikey: Supabase publishable key, Authorization: Bearer publishable key.

## Security
Never expose service-role/secret keys. ESP32 sample uses insecure TLS only for bench testing; install CA validation for production. Add rate limiting, key rotation and monitoring before commercial rollout. Basic outlier detection is not a validated clinical alarm. Physical hardware tests and advanced Python analysis worker remain outstanding.

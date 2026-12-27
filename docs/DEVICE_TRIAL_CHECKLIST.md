# SensorHub device trial checklist

Use a non-clinical bench setup and a dedicated test workspace. Do not connect this prototype to clinical decisions or safety-critical control.

## 1. ESP32 / ESP8266 Wi-Fi sender

- [ ] Register a test device and copy its device key once.
- [ ] Set Wi-Fi credentials, device key and Supabase publishable key in the firmware.
- [ ] For bench connectivity only, understand that the example's insecure TLS switch disables certificate verification.
- [ ] Before any deployment outside a controlled bench, set `SENSORHUB_TEST_TLS_INSECURE` to `0` and add the correct root CA certificate.
- [ ] Send temperature, humidity and at least one custom metric.
- [ ] Confirm the device's last-seen timestamp and readings appear in the correct customer dashboard.
- [ ] Disconnect Wi-Fi, restore it and verify the sender recovers without blocking the sensing/control loop.

## 2. Arduino Nano / Uno serial gateway

- [ ] Configure `SENSORHUB_DEVICE_KEY`, `SENSORHUB_PUBLISHABLE_KEY`, serial port and baud rate on the Pi/Linux gateway.
- [ ] Make the Arduino emit one valid JSON object per line.
- [ ] Confirm standard fields and custom JSON metrics are forwarded.
- [ ] Disconnect/reconnect the USB serial link and confirm gateway recovery.
- [ ] Verify malformed serial lines do not terminate the gateway.

## 3. Raspberry Pi client

- [ ] Set the two required environment variables.
- [ ] Connect the actual sensor-reading function to `send_reading()`.
- [ ] Confirm standard fields and custom metrics appear in the dashboard.
- [ ] Verify retry behavior during a temporary network interruption.

## 4. Platform and security checks

- [ ] Confirm a device key works only for its registered active device.
- [ ] Rotate the key; verify the old key is rejected and the new key works.
- [ ] Pause the device; verify ingestion is rejected. Resume it and verify ingestion works again.
- [ ] Confirm ingestion above 300 readings per minute is rate-limited.
- [ ] Verify one customer cannot see another customer's devices or readings.
- [ ] Expire a test customer's access grant; verify data access is denied while workspace identity remains visible.
- [ ] Re-enable access and verify the dashboard unlocks.

## 5. Analysis checks

- [ ] Enable analysis for a test project and choose modules.
- [ ] Send a small known dataset with standard and custom metrics.
- [ ] Run analysis for the device and verify a completed job and saved results.
- [ ] Confirm standard channels are not double-counted when also present in the raw JSON payload.
- [ ] Confirm display-only projects do not show or run analysis.

## Pass criteria

A test passes only when the dashboard shows the expected readings, the device state is correct, and the access boundary behaves as expected. Record board model, firmware version, gateway version, network type, test date, and any failure logs.

SensorHub analysis is advisory. It is not a validated medical alarm, clinical decision system or safety control.

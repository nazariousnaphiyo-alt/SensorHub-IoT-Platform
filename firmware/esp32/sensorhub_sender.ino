// SensorHub ESP32 / ESP8266 sender template.
// Merge with your existing sensor sketch. Keep safety-critical control local.
// TLS setInsecure() is for bench testing only; validate the server CA in production.
#include <WiFi.h>
#include <HTTPClient.h>
#include <WiFiClientSecure.h>
const char* WIFI_SSID = "YOUR_WIFI";
const char* WIFI_PASSWORD = "YOUR_WIFI_PASSWORD";
const char* DEVICE_KEY = "PASTE_DEVICE_KEY";
const char* API_URL = "https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading";
const char* SUPABASE_PUBLISHABLE_KEY = "YOUR_SUPABASE_PUBLISHABLE_KEY";
void connectSensorHubWifi() {
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  while (WiFi.status() != WL_CONNECTED) delay(500);
}
void sendSensorHub(float temperature, float humidity) {
  if (WiFi.status() != WL_CONNECTED) return;
  WiFiClientSecure client;
  client.setInsecure(); // TEST ONLY; replace with root CA validation.
  HTTPClient http;
  if (!http.begin(client, API_URL)) return;
  http.addHeader("Content-Type", "application/json");
  http.addHeader("apikey", SUPABASE_PUBLISHABLE_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_PUBLISHABLE_KEY);
  String body = "{\"p_device_key\":\"";
  body += DEVICE_KEY;
  body += "\",\"p_temperature\":";
  body += String(temperature, 2);
  body += ",\"p_humidity\":";
  body += String(humidity, 2);
  body += ",\"p_payload\":{}}";
  int status = http.POST(body);
  Serial.printf("SensorHub HTTP status: %d\\n", status);
  http.end();
}
// Call connectSensorHubWifi() from setup() after Serial.begin().
// Call sendSensorHub(tempC, relativeHumidity) in loop() after sensor readings.

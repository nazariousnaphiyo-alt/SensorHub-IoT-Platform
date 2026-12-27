// SensorHub HTTPS sender for ESP32 and ESP8266.
// Merge sendSensorHub() into your existing sketch; keep all safety control local.
// Bench default permits insecure TLS for initial connectivity checks only.
// Before deployment, set SENSORHUB_TEST_TLS_INSECURE to 0 and provide the correct root CA.

#if defined(ESP8266)
  #include <ESP8266WiFi.h>
  #include <ESP8266HTTPClient.h>
#else
  #include <WiFi.h>
  #include <HTTPClient.h>
#endif
#include <WiFiClientSecure.h>
#include <math.h>

#define SENSORHUB_TEST_TLS_INSECURE 1
#ifndef SENSORHUB_ROOT_CA
  #define SENSORHUB_ROOT_CA ""
#endif

const char* WIFI_SSID = "YOUR_WIFI";
const char* WIFI_PASSWORD = "YOUR_WIFI_PASSWORD";
const char* DEVICE_KEY = "PASTE_DEVICE_KEY";
const char* SUPABASE_PUBLISHABLE_KEY = "YOUR_SUPABASE_PUBLISHABLE_KEY";
const char* SENSORHUB_API = "https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading";

bool connectSensorHubWiFi(uint32_t timeoutMs = 15000) {
  if (WiFi.status() == WL_CONNECTED) return true;
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);
  const uint32_t started = millis();
  while (WiFi.status() != WL_CONNECTED && millis() - started < timeoutMs) delay(250);
  return WiFi.status() == WL_CONNECTED;
}

String sensorHubNumber(float value, uint8_t decimals = 2) {
  return isnan(value) || isinf(value) ? "null" : String(value, decimals);
}

// metricsJson must be a valid JSON object, e.g. "{\"co2_ppm\":640,\"fan_rpm\":1200}".
bool sendSensorHub(float temperatureC, float humidityPct,
                   float pressureHpa = NAN, float batteryVoltage = NAN,
                   const String& metricsJson = "{}") {
  if (!connectSensorHubWiFi()) {
    Serial.println("SensorHub: Wi-Fi unavailable; reading not sent.");
    return false;
  }

  WiFiClientSecure client;
#if SENSORHUB_TEST_TLS_INSECURE
  client.setInsecure(); // BENCH TEST ONLY. Do not ship this setting.
#else
  client.setCACert(SENSORHUB_ROOT_CA);
#endif

  HTTPClient http;
  http.setTimeout(8000);
  if (!http.begin(client, SENSORHUB_API)) {
    Serial.println("SensorHub: HTTPS client could not start.");
    return false;
  }
  http.addHeader("Content-Type", "application/json");
  http.addHeader("apikey", SUPABASE_PUBLISHABLE_KEY);
  http.addHeader("Authorization", String("Bearer ") + SUPABASE_PUBLISHABLE_KEY);

  String body = "{\"p_device_key\":\"" + String(DEVICE_KEY) + "\",";
  body += "\"p_temperature\":" + sensorHubNumber(temperatureC) + ",";
  body += "\"p_humidity\":" + sensorHubNumber(humidityPct) + ",";
  body += "\"p_pressure\":" + sensorHubNumber(pressureHpa) + ",";
  body += "\"p_battery_voltage\":" + sensorHubNumber(batteryVoltage) + ",";
  body += "\"p_signal_strength\":" + String(WiFi.RSSI()) + ",";
  body += "\"p_payload\":" + metricsJson + "}";

  const int status = http.POST(body);
  const String response = http.getString();
  http.end();

  Serial.printf("SensorHub HTTP status: %d\n", status);
  if (status < 200 || status >= 300) {
    Serial.println(response);
    return false;
  }
  return true;
}

// Example integration:
// void setup() { Serial.begin(115200); connectSensorHubWiFi(); }
// void loop() {
//   float tempC = readYourTemperatureSensor();
//   float rh = readYourHumiditySensor();
//   sendSensorHub(tempC, rh, NAN, NAN, "{\"co2_ppm\":640}");
//   delay(10000);
// }

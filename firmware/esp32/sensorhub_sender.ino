#include <WiFi.h>
#include <HTTPClient.h>
#include <WiFiClientSecure.h>
const char* WIFI_SSID="YOUR_WIFI";
const char* WIFI_PASSWORD="YOUR_PASSWORD";
const char* DEVICE_KEY="PASTE_DEVICE_KEY";
const char* API="https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading";
const char* PUBKEY="YOUR_SUPABASE_PUBLISHABLE_KEY";
void sendSensorHub(float t,float h){
 if(WiFi.status()!=WL_CONNECTED)return;
 WiFiClientSecure c; c.setInsecure(); // TEST ONLY: install CA validation for production
 HTTPClient http; http.begin(c,API); http.addHeader("Content-Type","application/json");
 http.addHeader("apikey",PUBKEY);http.addHeader("Authorization",String("Bearer ")+PUBKEY);
 String b="{\"p_device_key\":\""+String(DEVICE_KEY)+"\",\"p_temperature\":"+String(t,2)+",\"p_humidity\":"+String(h,2)+",\"p_payload\":{}}";
 http.POST(b);http.end();
}
// Call sendSensorHub(tempC, humidity) from your existing loop.

// Arduino Nano/Uno example for a serial gateway.
// SensorHub cloud connectivity is provided by a Raspberry Pi/PC gateway.
// Replace sensor reads with your own sensor libraries.
void setup(){ Serial.begin(115200); }
void loop(){
  float temperatureC = 24.8; // replace with real sensor reading
  float humidity = 55.1;     // replace with real sensor reading
  Serial.print("{\"temperature\":");
  Serial.print(temperatureC,2);
  Serial.print(",\"humidity\":");
  Serial.print(humidity,2);
  Serial.println("}");
  delay(5000);
}

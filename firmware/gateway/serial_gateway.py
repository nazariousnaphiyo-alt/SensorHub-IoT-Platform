# Arduino Nano/Uno serial gateway: run on Raspberry Pi/Linux
# pip install pyserial requests
import json,serial,requests,time
s=serial.Serial("/dev/ttyUSB0",115200,timeout=2)
KEY="PASTE_DEVICE_KEY"
API="https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading"
PUB="YOUR_SUPABASE_PUBLISHABLE_KEY"
while True:
 line=s.readline().decode(errors="ignore").strip()
 if not line: continue
 try:
  d=json.loads(line)
  body={"p_device_key":KEY,"p_temperature":d.get("temperature"),"p_humidity":d.get("humidity"),"p_payload":d}
  r=requests.post(API,json=body,headers={"apikey":PUB,"Authorization":"Bearer "+PUB},timeout=10)
  print(r.status_code,r.text)
 except Exception as e: print(e);time.sleep(1)

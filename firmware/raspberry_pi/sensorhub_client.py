# Raspberry Pi client: pip install requests
import requests
KEY="PASTE_DEVICE_KEY"
API="https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading"
PUB="YOUR_SUPABASE_PUBLISHABLE_KEY"
def send_reading(temp=None,humidity=None,**metrics):
 body={"p_device_key":KEY,"p_temperature":temp,"p_humidity":humidity,"p_payload":metrics}
 r=requests.post(API,json=body,headers={"apikey":PUB,"Authorization":"Bearer "+PUB},timeout=10)
 r.raise_for_status()
# Example: send_reading(24.8,55.1,co2_ppm=640)

"""SensorHub HTTPS client for Raspberry Pi / Linux.
Install: python -m pip install requests
Set SENSORHUB_DEVICE_KEY and SENSORHUB_PUBLISHABLE_KEY in the environment.
"""
import os
import time
import requests
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

API_URL = "https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading"
DEVICE_KEY = os.environ["SENSORHUB_DEVICE_KEY"]
PUBLISHABLE_KEY = os.environ["SENSORHUB_PUBLISHABLE_KEY"]

session = requests.Session()
retry = Retry(total=3, backoff_factor=1, status_forcelist=[429, 500, 502, 503, 504], allowed_methods=["POST"])
session.mount("https://", HTTPAdapter(max_retries=retry))
HEADERS = {
    "Content-Type": "application/json",
    "apikey": PUBLISHABLE_KEY,
    "Authorization": "Bearer " + PUBLISHABLE_KEY,
}

def send_reading(temperature=None, humidity=None, pressure=None,
                 battery_voltage=None, signal_strength=None, **metrics):
    body = {
        "p_device_key": DEVICE_KEY,
        "p_temperature": temperature,
        "p_humidity": humidity,
        "p_pressure": pressure,
        "p_battery_voltage": battery_voltage,
        "p_signal_strength": signal_strength,
        "p_payload": metrics,
    }
    response = session.post(API_URL, json=body, headers=HEADERS, timeout=10)
    response.raise_for_status()
    return response.json()

if __name__ == "__main__":
    # Replace this demonstration with readings from your actual sensors.
    while True:
        try:
            send_reading(24.8, 55.1, 1008.4, 3.9, -62, co2_ppm=640)
        except requests.RequestException as error:
            print("SensorHub transmission failed:", error)
        time.sleep(10)

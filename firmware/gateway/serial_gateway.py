"""Arduino Nano/Uno serial-to-SensorHub gateway.
The microcontroller emits one JSON object per line, for example:
{"temperature":24.8,"humidity":55.1,"pressure":1008.4,"co2_ppm":640}
Install: python -m pip install pyserial requests
Configure SENSORHUB_DEVICE_KEY and SENSORHUB_PUBLISHABLE_KEY as environment variables.
"""
import json
import logging
import os
import time

import requests
import serial
from requests.adapters import HTTPAdapter
from urllib3.util.retry import Retry

API_URL = "https://ldfpvohfbrbddbgvvifm.supabase.co/rest/v1/rpc/ingest_sensor_reading"
SERIAL_PORT = os.getenv("SENSORHUB_SERIAL_PORT", "/dev/ttyUSB0")
BAUD_RATE = int(os.getenv("SENSORHUB_BAUD_RATE", "115200"))
DEVICE_KEY = os.environ["SENSORHUB_DEVICE_KEY"]
PUBLISHABLE_KEY = os.environ["SENSORHUB_PUBLISHABLE_KEY"]

logging.basicConfig(level=logging.INFO, format="%(asctime)s %(levelname)s %(message)s")
session = requests.Session()
retry = Retry(total=3, backoff_factor=1, status_forcelist=[429, 500, 502, 503, 504], allowed_methods=["POST"])
session.mount("https://", HTTPAdapter(max_retries=retry))
headers = {
    "Content-Type": "application/json",
    "apikey": PUBLISHABLE_KEY,
    "Authorization": "Bearer " + PUBLISHABLE_KEY,
}

def send_reading(reading: dict) -> None:
    if not isinstance(reading, dict):
        raise ValueError("Serial line must contain a JSON object.")
    standard = {
        "p_device_key": DEVICE_KEY,
        "p_temperature": reading.get("temperature"),
        "p_humidity": reading.get("humidity"),
        "p_pressure": reading.get("pressure"),
        "p_battery_voltage": reading.get("battery_voltage"),
        "p_signal_strength": reading.get("signal_strength"),
        "p_payload": reading,
    }
    response = session.post(API_URL, json=standard, headers=headers, timeout=10)
    response.raise_for_status()

def main() -> None:
    while True:
        try:
            with serial.Serial(SERIAL_PORT, BAUD_RATE, timeout=2) as port:
                logging.info("Serial gateway connected on %s at %s baud", SERIAL_PORT, BAUD_RATE)
                while True:
                    line = port.readline().decode("utf-8", errors="replace").strip()
                    if not line:
                        continue
                    try:
                        reading = json.loads(line)
                        send_reading(reading)
                        logging.info("Reading forwarded to SensorHub.")
                    except (json.JSONDecodeError, ValueError, requests.RequestException) as exc:
                        logging.warning("Reading not forwarded: %s", exc)
        except (serial.SerialException, OSError) as exc:
            logging.error("Serial connection unavailable: %s. Retrying in 5 seconds.", exc)
            time.sleep(5)

if __name__ == "__main__":
    main()

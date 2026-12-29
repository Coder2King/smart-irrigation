"""
Objective 3 evaluation - live test against the currently-running deployment.

Polls users/{uid}/telemetry/latest once per second for DURATION_S seconds and
records, for each poll:
  - local receive time (ms)
  - REST request round-trip time (ms)  -> "cloud query latency"
  - the Firebase server timestamp attached to the telemetry (ms)
  - XBee RSSI, soil moisture, flow, pump state

Used to derive (post-hoc, by analyze_live.py):
  - End-to-end update cadence (expected every SEND_INTERVAL_MS=3000ms from the
    ESP32) -> packet delivery ratio proxy for the XBee link + pipeline.
  - "Sensor update -> cloud" latency (time between the Firebase server
    timestamp changing and this poller observing the new value).
"""
import csv
import json
import os
import time
import urllib.request

BASE = os.environ["FIREBASE_DATABASE_URL"]
SECRET = os.environ["FIREBASE_DATABASE_SECRET"]
UID = os.environ["FIREBASE_UID"]
DURATION_S = 240
INTERVAL_S = 1.0

URL = f"{BASE}/users/{UID}/telemetry/latest.json?auth={SECRET}"


def fetch():
    with urllib.request.urlopen(URL) as r:
        return json.loads(r.read())


rows = []
start = time.time()
n = 0
while time.time() - start < DURATION_S:
    t0 = time.time()
    try:
        data = fetch()
    except Exception as e:
        data = {}
        print("fetch error:", e)
    t1 = time.time()
    rows.append({
        "poll_unix_ms": int(t1 * 1000),
        "request_rtt_ms": round((t1 - t0) * 1000, 1),
        "server_timestamp_ms": data.get("timestamp", ""),
        "rssi_dbm": data.get("xbee_rssi_dbm", ""),
        "soil1_pct": data.get("soil1_pct", ""),
        "flow1_lpm": data.get("flow1_lpm", ""),
        "pump1_state": data.get("pump1_state", ""),
    })
    n += 1
    elapsed = time.time() - t0
    if elapsed < INTERVAL_S:
        time.sleep(INTERVAL_S - elapsed)

with open("evaluation/data/live_poll_samples.csv", "w", newline="") as f:
    w = csv.DictWriter(f, fieldnames=rows[0].keys())
    w.writeheader()
    w.writerows(rows)

print(f"collected {n} samples over {time.time()-start:.1f}s -> evaluation/data/live_poll_samples.csv")

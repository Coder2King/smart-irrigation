"""
Objective 3 evaluation - pulls real historical data already logged by the
deployed system (telemetry/history, watering_history, billing/daily) from
Firebase RTDB via the read-only REST API, and computes the summary metrics
needed for:
  - Communication reliability (XBee RSSI, history-push gap analysis)
  - Water usage efficiency (watering session volumes/durations/triggers)
  - Overall effectiveness (soil moisture / tank level maintenance)

Writes CSVs to evaluation/data/ for graphing, and prints a summary report.
"""
import csv
import json
import os
import statistics
import urllib.request
from datetime import datetime, timedelta, timezone

BASE = os.environ["FIREBASE_DATABASE_URL"]
SECRET = os.environ["FIREBASE_DATABASE_SECRET"]
MY_TZ = timezone(timedelta(hours=8))  # Malaysia time, matches NTP_UTC_OFFSET_SEC

UIDS = {
    "deviceA": os.environ["FIREBASE_UID_A"],
    "deviceB": os.environ["FIREBASE_UID_B"],
}

HISTORY_INTERVAL_MS = 60_000  # expected gap between telemetry/history pushes


def fetch(path):
    url = f"{BASE}/{path}.json?auth={SECRET}"
    with urllib.request.urlopen(url) as r:
        return json.loads(r.read())


def to_local(ts_ms):
    return datetime.fromtimestamp(ts_ms / 1000.0, tz=MY_TZ).strftime("%Y-%m-%d %H:%M:%S")


def analyze_telemetry_history(label, uid):
    data = fetch(f"users/{uid}/telemetry/history")
    if not data:
        print(f"[{label}] no telemetry/history")
        return []

    records = []
    for key, rec in data.items():
        if "timestamp" not in rec:
            continue
        records.append(rec)
    records.sort(key=lambda r: r["timestamp"])

    csv_path = f"evaluation/data/telemetry_history_{label}.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["timestamp_ms", "datetime_local", "rssi_dbm", "soil1_pct",
                     "flow1_lpm", "tank_level_pct", "tank_level_liters",
                     "temp_c", "humidity_pct", "pump1_state"])
        for r in records:
            w.writerow([
                r["timestamp"], to_local(r["timestamp"]),
                r.get("xbee_rssi_dbm", ""), r.get("soil1_pct", ""),
                r.get("flow1_lpm", ""), r.get("tank_level_pct", ""),
                r.get("tank_level_liters", ""), r.get("temp_c", ""),
                r.get("humidity_pct", ""), r.get("pump1_state", ""),
            ])

    ts = [r["timestamp"] for r in records]
    gaps = [b - a for a, b in zip(ts, ts[1:])]
    expected_pushes = (ts[-1] - ts[0]) / HISTORY_INTERVAL_MS + 1 if len(ts) > 1 else 1
    reliability_pct = 100.0 * len(records) / expected_pushes if expected_pushes > 0 else 100.0

    rssis = [r["xbee_rssi_dbm"] for r in records if "xbee_rssi_dbm" in r]
    soils = [r["soil1_pct"] for r in records if "soil1_pct" in r]
    tanks = [r["tank_level_pct"] for r in records if "tank_level_pct" in r]

    print(f"\n=== [{label}] telemetry/history ({uid}) ===")
    print(f"  records: {len(records)}")
    print(f"  time range: {to_local(ts[0])}  ->  {to_local(ts[-1])}  "
          f"({(ts[-1]-ts[0])/3600000.0:.2f} hours)")
    if gaps:
        print(f"  push interval (expected {HISTORY_INTERVAL_MS/1000:.0f}s): "
              f"min={min(gaps)/1000:.1f}s  mean={statistics.mean(gaps)/1000:.1f}s  "
              f"max={max(gaps)/1000:.1f}s  stdev={statistics.pstdev(gaps)/1000:.2f}s")
        big_gaps = [g for g in gaps if g > HISTORY_INTERVAL_MS * 1.5]
        print(f"  gaps > 1.5x expected: {len(big_gaps)} "
              f"(largest = {max(big_gaps)/1000:.1f}s)" if big_gaps else "  gaps > 1.5x expected: 0")
        print(f"  estimated pipeline reliability (pushes/expected): {reliability_pct:.2f}%")
    if rssis:
        print(f"  XBee RSSI (dBm): n={len(rssis)} mean={statistics.mean(rssis):.1f} "
              f"min={min(rssis)} max={max(rssis)} stdev={statistics.pstdev(rssis):.2f}")
    if soils:
        in_band = sum(1 for s in soils if 30.0 <= s <= 70.0)
        print(f"  Soil moisture: n={len(soils)} mean={statistics.mean(soils):.1f}% "
              f"min={min(soils):.1f}% max={max(soils):.1f}% "
              f"in target band [30,70]%: {100.0*in_band/len(soils):.1f}%")
    if tanks:
        print(f"  Tank level: mean={statistics.mean(tanks):.1f}% min={min(tanks):.1f}% max={max(tanks):.1f}%")
    print(f"  -> wrote {csv_path}")

    return records


def analyze_watering_history(label, uid):
    data = fetch(f"users/{uid}/watering_history")
    if not data:
        print(f"[{label}] no watering_history")
        return []

    records = list(data.values())
    records.sort(key=lambda r: r.get("start_time", 0))

    csv_path = f"evaluation/data/watering_sessions_{label}.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["start_time_local", "end_time_local", "duration_s", "volume_l",
                     "start_moisture_pct", "end_moisture_pct", "moisture_gain_pct",
                     "trigger", "ongoing"])
        for r in records:
            st = r.get("start_time", 0)
            et = r.get("end_time", 0)
            w.writerow([
                to_local(st) if st else "", to_local(et) if et else "",
                r.get("duration_s", ""), r.get("volume_l", ""),
                r.get("start_moisture_pct", ""), r.get("end_moisture_pct", ""),
                round((r.get("end_moisture_pct", 0) or 0) - (r.get("start_moisture_pct", 0) or 0), 2),
                r.get("trigger", ""), r.get("ongoing", False),
            ])

    print(f"\n=== [{label}] watering_history ({uid}) ===")
    print(f"  sessions: {len(records)}")
    by_trigger = {}
    for r in records:
        if r.get("ongoing"):
            continue
        t = r.get("trigger", "unknown")
        by_trigger.setdefault(t, []).append(r)
    for t, recs in by_trigger.items():
        vols = [r.get("volume_l", 0) or 0 for r in recs]
        durs = [r.get("duration_s", 0) or 0 for r in recs]
        gains = [(r.get("end_moisture_pct", 0) or 0) - (r.get("start_moisture_pct", 0) or 0) for r in recs]
        starts = [r.get("start_moisture_pct", 0) or 0 for r in recs]
        print(f"  trigger='{t}': n={len(recs)}  total_volume={sum(vols):.3f} L  "
              f"avg_volume={statistics.mean(vols):.3f} L  avg_duration={statistics.mean(durs):.1f} s")
        print(f"      avg_start_moisture={statistics.mean(starts):.1f}%  "
              f"avg_moisture_gain={statistics.mean(gains):.1f} pts")
    print(f"  -> wrote {csv_path}")
    return records


def analyze_billing(label, uid):
    daily = fetch(f"users/{uid}/billing/daily")
    if not daily:
        return
    csv_path = f"evaluation/data/daily_water_usage_{label}.csv"
    with open(csv_path, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["date", "liters_total", "estimated_bill_rm"])
        for date in sorted(daily.keys()):
            d = daily[date]
            w.writerow([date, d.get("liters_total", 0), d.get("estimated_bill", 0)])
    print(f"\n=== [{label}] billing/daily ({uid}) ===")
    for date in sorted(daily.keys()):
        d = daily[date]
        print(f"  {date}: {d.get('liters_total', 0):.3f} L  (RM {d.get('estimated_bill', 0):.4f})")
    print(f"  -> wrote {csv_path}")


if __name__ == "__main__":
    for label, uid in UIDS.items():
        analyze_telemetry_history(label, uid)
        analyze_watering_history(label, uid)
        analyze_billing(label, uid)

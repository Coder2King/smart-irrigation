"""
Analyzes evaluation/data/live_poll_samples.csv (produced by live_poll.py):
  - REST query round-trip time stats         -> "cloud read latency"
  - Distinct telemetry update intervals       -> end-to-end update cadence /
                                                   packet delivery ratio proxy
  - poll-to-server-timestamp delta on the
    first poll that observes each new value   -> "data freshness" latency
"""
import csv
import statistics

EXPECTED_INTERVAL_S = 3.0  # SEND_INTERVAL_MS on the ESP32

with open("evaluation/data/live_poll_samples.csv", newline="") as f:
    rows = list(csv.DictReader(f))

rtts = [float(r["request_rtt_ms"]) for r in rows if r["request_rtt_ms"]]
print(f"Samples: {len(rows)}")
print(f"\n-- REST cloud-read round-trip time (ms) --")
print(f"  mean={statistics.mean(rtts):.1f}  median={statistics.median(rtts):.1f}  "
      f"min={min(rtts):.1f}  max={max(rtts):.1f}  stdev={statistics.pstdev(rtts):.1f}")

# Distinct server timestamps -> update events
update_events = []  # (poll_unix_ms, server_timestamp_ms)
last_ts = None
for r in rows:
    st = r["server_timestamp_ms"]
    if not st:
        continue
    st = int(st)
    if st != last_ts:
        update_events.append((int(r["poll_unix_ms"]), st))
        last_ts = st

print(f"\n-- Telemetry update events observed: {len(update_events)} --")
intervals = [(b[1] - a[1]) / 1000.0 for a, b in zip(update_events, update_events[1:])]
if intervals:
    print(f"  inter-update interval (server timestamps), expected {EXPECTED_INTERVAL_S}s:")
    print(f"    mean={statistics.mean(intervals):.2f}s  min={min(intervals):.2f}s  "
          f"max={max(intervals):.2f}s  stdev={statistics.pstdev(intervals):.2f}s")
    on_time = sum(1 for i in intervals if i <= EXPECTED_INTERVAL_S * 1.5)
    print(f"  intervals <= 1.5x expected ({EXPECTED_INTERVAL_S*1.5}s): {on_time}/{len(intervals)} "
          f"({100.0*on_time/len(intervals):.1f}%)")
    expected_updates = (update_events[-1][1] - update_events[0][1]) / 1000.0 / EXPECTED_INTERVAL_S
    print(f"  expected updates over observed span: {expected_updates:.1f}")
    print(f"  packet delivery ratio proxy (actual/expected): "
          f"{100.0*(len(update_events)-1)/expected_updates:.1f}%")

# Freshness latency: poll_unix_ms - server_timestamp_ms for each new-value poll
freshness = [(p - s) for p, s in update_events]
print(f"\n-- 'Data freshness' latency (poller-observed-time minus Firebase server timestamp), ms --")
print(f"  mean={statistics.mean(freshness):.1f}  median={statistics.median(freshness):.1f}  "
      f"min={min(freshness):.1f}  max={max(freshness):.1f}  stdev={statistics.pstdev(freshness):.1f}")
print("  (includes up to ~1000ms polling granularity; a real-time RTDB listener")
print("   in the app is typically faster since it pushes on write rather than polling)")

rssis = [float(r["rssi_dbm"]) for r in rows if r["rssi_dbm"]]
if rssis:
    print(f"\n-- RSSI during live window (dBm) --")
    print(f"  mean={statistics.mean(rssis):.1f}  min={min(rssis):.1f}  max={max(rssis):.1f}")

"""
Breaks down telemetry/history push-interval gaps into bands so extended
development/power-off outages can be separated from genuine link-level
packet loss, and computes an "operational reliability" figure that excludes
outages longer than OUTAGE_THRESHOLD_S (the device being switched off is not
a communication-reliability issue).
"""
import csv
import statistics
import sys

HISTORY_INTERVAL_S = 60
OUTAGE_THRESHOLD_S = 600  # >10 min gap = treated as device powered off, not packet loss


def analyze(path):
    with open(path, newline="") as f:
        rows = list(csv.DictReader(f))

    ts = [int(r["timestamp_ms"]) for r in rows]
    gaps_s = [(b - a) / 1000.0 for a, b in zip(ts, ts[1:])]

    normal = [g for g in gaps_s if g <= HISTORY_INTERVAL_S * 1.5]
    minor = [g for g in gaps_s if HISTORY_INTERVAL_S * 1.5 < g <= OUTAGE_THRESHOLD_S]
    outage = [g for g in gaps_s if g > OUTAGE_THRESHOLD_S]

    total_span_s = (ts[-1] - ts[0]) / 1000.0
    outage_time_s = sum(outage)
    operational_span_s = total_span_s - outage_time_s

    expected_pushes_operational = operational_span_s / HISTORY_INTERVAL_S
    actual_pushes = len(ts)
    operational_reliability = 100.0 * actual_pushes / expected_pushes_operational if expected_pushes_operational > 0 else 0

    print(f"\n=== Gap analysis: {path} ===")
    print(f"  total records: {len(ts)}")
    print(f"  total span: {total_span_s/3600:.2f} h")
    print(f"  normal gaps (<= {HISTORY_INTERVAL_S*1.5:.0f}s): {len(normal)}  "
          f"(mean={statistics.mean(normal):.1f}s, stdev={statistics.pstdev(normal):.1f}s)" if normal else "  normal gaps: 0")
    print(f"  minor gaps ({HISTORY_INTERVAL_S*1.5:.0f}s - {OUTAGE_THRESHOLD_S}s): {len(minor)}  "
          + (f"values(s)={sorted(round(g,1) for g in minor)}" if minor else ""))
    print(f"  outage gaps (> {OUTAGE_THRESHOLD_S}s): {len(outage)}  "
          + (f"total outage time={outage_time_s/3600:.2f} h, "
             f"values(h)={sorted(round(g/3600,2) for g in outage)}" if outage else ""))
    print(f"  operational span (excl. outages): {operational_span_s/3600:.2f} h")
    print(f"  expected pushes in operational span: {expected_pushes_operational:.0f}")
    print(f"  actual pushes: {actual_pushes}")
    print(f"  operational pipeline reliability: {operational_reliability:.2f}%")


if __name__ == "__main__":
    for p in sys.argv[1:]:
        analyze(p)

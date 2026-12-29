"""
Combines watering_sessions_deviceA.csv (old account, multi-day) and
watering_sessions_deviceB.csv (new account, created today) into one
trigger-grouped summary for the water-usage-efficiency results.
"""
import csv
import statistics

FILES = {
    "old account (multi-day)": "evaluation/data/watering_sessions_deviceA.csv",
    "new account (today)": "evaluation/data/watering_sessions_deviceB.csv",
}

all_rows = []
for label, path in FILES.items():
    with open(path, newline="") as f:
        for r in csv.DictReader(f):
            r["_source"] = label
            all_rows.append(r)

by_trigger = {}
for r in all_rows:
    if r.get("ongoing", "False") == "True":
        continue
    t = r.get("trigger", "unknown")
    by_trigger.setdefault(t, []).append(r)

print(f"Total sessions combined: {len(all_rows)}\n")
print(f"{'Trigger':<10} {'n':>4} {'Total Vol (L)':>14} {'Avg Vol (L)':>12} "
      f"{'Avg Dur (s)':>12} {'Avg Start %':>12} {'Avg Gain (pts)':>14}")

grand_vol = 0.0
for t, recs in by_trigger.items():
    vols = [float(r["volume_l"] or 0) for r in recs]
    durs = [float(r["duration_s"] or 0) for r in recs]
    starts = [float(r["start_moisture_pct"] or 0) for r in recs]
    gains = [float(r["moisture_gain_pct"] or 0) for r in recs]
    grand_vol += sum(vols)
    print(f"{t:<10} {len(recs):>4} {sum(vols):>14.3f} {statistics.mean(vols):>12.3f} "
          f"{statistics.mean(durs):>12.1f} {statistics.mean(starts):>12.1f} {statistics.mean(gains):>14.1f}")

print(f"\nGrand total volume across all sessions/triggers: {grand_vol:.3f} L")

# combined daily usage table
print("\n--- Combined daily water usage ---")
daily_rows = []
for label, path in {
    "old account": "evaluation/data/daily_water_usage_deviceA.csv",
    "new account": "evaluation/data/daily_water_usage_deviceB.csv",
}.items():
    with open(path, newline="") as f:
        for r in csv.DictReader(f):
            daily_rows.append((r["date"], label, float(r["liters_total"]), float(r["estimated_bill_rm"])))

daily_rows.sort()
out_path = "evaluation/data/combined_daily_water_usage.csv"
with open(out_path, "w", newline="") as f:
    w = csv.writer(f)
    w.writerow(["date", "account", "liters_total", "estimated_bill_rm"])
    for row in daily_rows:
        w.writerow(row)
        print(f"  {row[0]}  [{row[1]:>11}]  {row[2]:.3f} L  (RM {row[3]:.4f})")
print(f"-> wrote {out_path}")

# combined trigger-grouped CSV for graphing
out_path2 = "evaluation/data/combined_watering_sessions.csv"
with open(out_path2, "w", newline="") as f:
    fieldnames = list(all_rows[0].keys())
    w = csv.DictWriter(f, fieldnames=fieldnames)
    w.writeheader()
    w.writerows(all_rows)
print(f"-> wrote {out_path2}  ({len(all_rows)} rows)")

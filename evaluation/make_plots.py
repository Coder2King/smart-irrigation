"""
Objective 3 evaluation - generates all result graphs from the CSVs in
evaluation/data/ and saves them as PNGs in evaluation/plots/.
"""
import csv
import os
from datetime import datetime

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.dates as mdates

DATA = "evaluation/data"
OUT = "evaluation/plots"
os.makedirs(OUT, exist_ok=True)


def load_csv(path):
    with open(path, newline="") as f:
        return list(csv.DictReader(f))


def parse_dt(s):
    return datetime.strptime(s, "%Y-%m-%d %H:%M:%S")


# ---------------------------------------------------------------------------
# 1. Range test: RSSI vs elapsed time, with GPS distance checkpoints
# ---------------------------------------------------------------------------
def plot_range_test():
    rows = load_csv(f"{DATA}/range_test_rssi.csv")
    x, y = [], []
    for r in rows:
        if r["rssi_dbm"]:
            x.append(float(r["elapsed_min"]))
            y.append(float(r["rssi_dbm"]))

    fig, ax = plt.subplots(figsize=(9, 5))
    ax.plot(x, y, marker="o", color="tab:blue", label="XBee RSSI")

    ax.set_ylim(-100, -20)

    # annotate distance checkpoints near the top, arrow down to the point
    for r in rows:
        if r["gps_distance_m"]:
            xv = float(r["elapsed_min"])
            yv = float(r["rssi_dbm"])
            ax.annotate(f"{r['gps_distance_m']} m (GPS)",
                         xy=(xv, yv), xytext=(xv, -28),
                         ha="center", fontsize=9, color="tab:red",
                         arrowprops=dict(arrowstyle="->", color="tab:red"))

    # shade the gap region (165s gap before elapsed=7.05)
    ax.axvspan(4.30, 7.05, color="orange", alpha=0.15, label="165s push gap")

    ax.axhline(-92, color="gray", linestyle="--", linewidth=1,
               label="historical RSSI floor (-92 dBm)")

    ax.set_xlabel("Elapsed time since walk start (min)")
    ax.set_ylabel("XBee RSSI (dBm)")
    ax.set_title("Outdoor LOS Range Test - RSSI vs Time (2026-06-14)")
    ax.legend(loc="lower right")
    ax.grid(True, alpha=0.3)
    fig.tight_layout()
    fig.savefig(f"{OUT}/01_range_test_rssi.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 2. RSSI distribution histograms (deviceA vs deviceB)
# ---------------------------------------------------------------------------
def plot_rssi_distribution():
    fig, axes = plt.subplots(1, 2, figsize=(10, 4.5), sharey=True)
    for ax, (label, path) in zip(axes, [
        ("deviceA (old account, 5 days)", f"{DATA}/telemetry_history_deviceA.csv"),
        ("deviceB (new account, today)", f"{DATA}/telemetry_history_deviceB.csv"),
    ]):
        rows = load_csv(path)
        vals = [float(r["rssi_dbm"]) for r in rows if r["rssi_dbm"]]
        ax.hist(vals, bins=20, color="tab:blue", edgecolor="black", alpha=0.8)
        ax.set_title(label)
        ax.set_xlabel("RSSI (dBm)")
        ax.axvline(sum(vals) / len(vals), color="red", linestyle="--",
                   label=f"mean = {sum(vals)/len(vals):.1f} dBm")
        ax.legend()
        ax.grid(True, alpha=0.3)
    axes[0].set_ylabel("Count")
    fig.suptitle("XBee RSSI Distribution")
    fig.tight_layout()
    fig.savefig(f"{OUT}/02_rssi_distribution.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 3. Communication reliability summary bar chart
# ---------------------------------------------------------------------------
def plot_reliability_summary():
    labels = [
        "deviceA\noperational\nreliability\n(5 days)",
        "deviceB\noperational\nreliability\n(today)",
        "Live PDR proxy\n(1Hz, 240s)",
        "Range-test window\nreliability\n(max distance)",
    ]
    values = [97.83, 92.21, 88.6, 85.9]
    colors = ["tab:green", "tab:green", "tab:blue", "tab:orange"]

    fig, ax = plt.subplots(figsize=(8, 5))
    bars = ax.bar(labels, values, color=colors, edgecolor="black")
    for b, v in zip(bars, values):
        ax.text(b.get_x() + b.get_width() / 2, v + 1, f"{v:.1f}%",
                ha="center", fontsize=10)
    ax.set_ylim(0, 110)
    ax.set_ylabel("Reliability / PDR (%)")
    ax.set_title("Communication Reliability Summary")
    ax.grid(True, axis="y", alpha=0.3)
    fig.tight_layout()
    fig.savefig(f"{OUT}/03_reliability_summary.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 4. Data latency histograms (RTT + freshness)
# ---------------------------------------------------------------------------
def plot_latency():
    rows = load_csv(f"{DATA}/live_poll_samples.csv")
    rtts = [float(r["request_rtt_ms"]) for r in rows if r["request_rtt_ms"]]

    # freshness: poll_unix_ms - server_timestamp_ms for new-value polls
    freshness = []
    last_ts = None
    for r in rows:
        st = r["server_timestamp_ms"]
        if not st:
            continue
        st = int(st)
        if st != last_ts:
            freshness.append(int(r["poll_unix_ms"]) - st)
            last_ts = st

    fig, axes = plt.subplots(1, 2, figsize=(10, 4.5))
    axes[0].hist(rtts, bins=20, color="tab:purple", edgecolor="black", alpha=0.8)
    axes[0].set_title("Cloud Read Round-Trip Time")
    axes[0].set_xlabel("RTT (ms)")
    axes[0].set_ylabel("Count")
    axes[0].axvline(sum(rtts) / len(rtts), color="red", linestyle="--",
                     label=f"mean = {sum(rtts)/len(rtts):.1f} ms")
    axes[0].legend()
    axes[0].grid(True, alpha=0.3)

    axes[1].hist(freshness, bins=15, color="tab:orange", edgecolor="black", alpha=0.8)
    axes[1].set_title("Data Freshness Latency")
    axes[1].set_xlabel("Poll time - server timestamp (ms)")
    axes[1].axvline(sum(freshness) / len(freshness), color="red", linestyle="--",
                     label=f"mean = {sum(freshness)/len(freshness):.0f} ms")
    axes[1].legend()
    axes[1].grid(True, alpha=0.3)

    fig.suptitle("Data Latency (1Hz live poll, 240s)")
    fig.tight_layout()
    fig.savefig(f"{OUT}/04_data_latency.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 5. Water usage by trigger: total volume + efficiency (L per moisture point)
# ---------------------------------------------------------------------------
def plot_water_usage_by_trigger():
    rows = load_csv(f"{DATA}/combined_watering_sessions.csv")
    by_trigger = {}
    for r in rows:
        if r.get("ongoing", "False") == "True":
            continue
        t = r.get("trigger", "unknown")
        by_trigger.setdefault(t, []).append(r)

    triggers, totals, eff = [], [], []
    for t, recs in by_trigger.items():
        vols = [float(r["volume_l"] or 0) for r in recs]
        gains = [float(r["moisture_gain_pct"] or 0) for r in recs]
        avg_vol = sum(vols) / len(vols)
        avg_gain = sum(gains) / len(gains)
        triggers.append(f"{t}\n(n={len(recs)})")
        totals.append(sum(vols))
        eff.append(avg_vol / avg_gain if avg_gain > 0 else 0)

    fig, axes = plt.subplots(1, 2, figsize=(10, 4.5))
    axes[0].bar(triggers, totals, color="tab:blue", edgecolor="black")
    axes[0].set_title("Total Water Volume by Trigger")
    axes[0].set_ylabel("Liters")
    axes[0].grid(True, axis="y", alpha=0.3)

    axes[1].bar(triggers, eff, color="tab:green", edgecolor="black")
    axes[1].set_title("Water Efficiency (lower = better)")
    axes[1].set_ylabel("Liters per moisture % point gained")
    axes[1].grid(True, axis="y", alpha=0.3)

    fig.suptitle("Water Usage Efficiency by Trigger Type (combined, 106 sessions)")
    fig.tight_layout()
    fig.savefig(f"{OUT}/05_water_usage_by_trigger.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 6. Daily water usage
# ---------------------------------------------------------------------------
def plot_daily_water_usage():
    rows = load_csv(f"{DATA}/combined_daily_water_usage.csv")
    labels = [f"{r['date']}\n({r['account']})" for r in rows]
    vols = [float(r["liters_total"]) for r in rows]

    fig, ax = plt.subplots(figsize=(8, 5))
    bars = ax.bar(labels, vols, color="tab:cyan", edgecolor="black")
    for b, v in zip(bars, vols):
        ax.text(b.get_x() + b.get_width() / 2, v + 1, f"{v:.1f} L", ha="center")
    ax.set_ylabel("Liters")
    ax.set_title("Daily Water Usage")
    ax.grid(True, axis="y", alpha=0.3)
    fig.tight_layout()
    fig.savefig(f"{OUT}/06_daily_water_usage.png", dpi=150)
    plt.close(fig)


# ---------------------------------------------------------------------------
# 7. Soil moisture band distribution (dry / target / wet)
# ---------------------------------------------------------------------------
def plot_soil_band_distribution():
    labels = []
    dry, band, wet = [], [], []
    for label, path in [
        ("deviceA\n(5 days)", f"{DATA}/telemetry_history_deviceA.csv"),
        ("deviceB\n(today)", f"{DATA}/telemetry_history_deviceB.csv"),
    ]:
        rows = load_csv(path)
        vals = [float(r["soil1_pct"]) for r in rows if r["soil1_pct"]]
        n = len(vals)
        labels.append(label)
        dry.append(100 * sum(1 for v in vals if v < 30) / n)
        band.append(100 * sum(1 for v in vals if 30 <= v <= 70) / n)
        wet.append(100 * sum(1 for v in vals if v > 70) / n)

    fig, ax = plt.subplots(figsize=(7, 5))
    ax.bar(labels, dry, label="< 30% (dry / stressed)", color="tab:red")
    ax.bar(labels, band, bottom=dry, label="30-70% (target band)", color="tab:green")
    bottom2 = [d + b for d, b in zip(dry, band)]
    ax.bar(labels, wet, bottom=bottom2, label="> 70% (wet)", color="tab:blue")

    for i, (d, b, w) in enumerate(zip(dry, band, wet)):
        ax.text(i, d / 2, f"{d:.1f}%", ha="center", color="white", fontsize=9)
        ax.text(i, d + b / 2, f"{b:.1f}%", ha="center", color="white", fontsize=9)
        ax.text(i, d + b + w / 2, f"{w:.1f}%", ha="center", color="white", fontsize=9)

    ax.set_ylabel("% of time")
    ax.set_title("Soil Moisture Time Distribution")
    ax.legend(loc="upper center", bbox_to_anchor=(0.5, -0.12), ncol=3)
    fig.tight_layout()
    fig.savefig(f"{OUT}/07_soil_band_distribution.png", dpi=150, bbox_inches="tight")
    plt.close(fig)


# ---------------------------------------------------------------------------
# 8. Soil moisture & tank level over time (deviceA, multi-day)
# ---------------------------------------------------------------------------
def plot_timeseries_deviceA():
    rows = load_csv(f"{DATA}/telemetry_history_deviceA.csv")
    times, soil, tank = [], [], []
    for r in rows:
        if r["soil1_pct"] and r["tank_level_pct"]:
            times.append(parse_dt(r["datetime_local"]))
            soil.append(float(r["soil1_pct"]))
            tank.append(float(r["tank_level_pct"]))

    fig, ax1 = plt.subplots(figsize=(12, 5))
    ax1.plot(times, soil, color="tab:green", linewidth=0.8, label="Soil moisture (%)")
    ax1.axhspan(30, 70, color="tab:green", alpha=0.1, label="Target band (30-70%)")
    ax1.set_ylabel("Soil moisture (%)", color="tab:green")
    ax1.set_ylim(0, 105)

    ax2 = ax1.twinx()
    ax2.plot(times, tank, color="tab:blue", linewidth=0.8, alpha=0.6, label="Tank level (%)")
    ax2.set_ylabel("Tank level (%)", color="tab:blue")
    ax2.set_ylim(0, 105)

    ax1.xaxis.set_major_formatter(mdates.DateFormatter("%m-%d %H:%M"))
    fig.autofmt_xdate()
    ax1.set_title("Soil Moisture & Tank Level over Time - deviceA (5 days)")
    fig.legend(loc="upper center", bbox_to_anchor=(0.5, -0.15), ncol=3)
    fig.tight_layout()
    fig.savefig(f"{OUT}/08_timeseries_deviceA.png", dpi=150, bbox_inches="tight")
    plt.close(fig)


if __name__ == "__main__":
    plot_range_test()
    plot_rssi_distribution()
    plot_reliability_summary()
    plot_latency()
    plot_water_usage_by_trigger()
    plot_daily_water_usage()
    plot_soil_band_distribution()
    plot_timeseries_deviceA()
    print(f"Wrote 8 figures to {OUT}/")

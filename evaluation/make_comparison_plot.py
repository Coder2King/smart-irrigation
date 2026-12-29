"""
Objective 3 evaluation - benchmarks Aquora's field-measured results against
3 representative systems from the FYP1 literature review:

  System A - "An Automated Irrigation System Using Sensors, GSM, Bluetooth
              and Cloud Technology" (2017): Arduino Uno + GSM/Bluetooth/Wi-Fi,
              Sparkfun cloud, generic Bluetooth app. No range/reliability/
              latency/water-efficiency figures reported.
  System B - "Smart Irrigation System Using IoT" (ICSCCC 2023): NodeMCU +
              Wi-Fi + Blynk, AccuWeather rain-skip, RMSE-calibrated sensor.
              States Wi-Fi cannot cover the whole field; no range/reliability/
              latency/water-efficiency-by-trigger figures reported.
  System C - "Research and Development of an IoT Smart Irrigation System for
              Farmland Based on LoRa and Edge Computing" (Agronomy, 2025):
              STM32 + LoRa (802.15.4g) + edge gateway + WeChat mini-program.
              Reports 4km max range / 0% packet loss within 3.5km and
              per-message transmission time, but no reliability % or
              water-efficiency-by-trigger breakdown.

Generates evaluation/plots/09_literature_comparison.png.
"""
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.colors as mcolors
import numpy as np

OUT = "evaluation/plots"
os.makedirs(OUT, exist_ok=True)


def plot_literature_comparison():
    fig, axes = plt.subplots(1, 2, figsize=(10, 4.5))

    # ------------------------------------------------------------------
    # Panel 1: which field-evaluation metrics each system reports
    # 0 = not reported, 1 = partial, 2 = fully reported
    # ------------------------------------------------------------------
    systems = [
        "System A\n(GSM/BT/Wi-Fi, 2017)",
        "System B\n(Wi-Fi + Blynk, 2023)",
        "System C\n(LoRa + Edge, 2025)",
        "Aquora\n(this work)",
    ]
    metrics = ["Range /\nRSSI", "Reliability\n(%)", "End-to-end\nlatency", "Water-eff.\nby trigger"]
    data = np.array([
        [0, 0, 0, 0],  # System A
        [0, 0, 0, 0],  # System B
        [2, 1, 2, 0],  # System C
        [2, 2, 2, 2],  # Aquora
    ])
    cmap = mcolors.ListedColormap(["#f4c7c3", "#fde9b6", "#c6e7c1"])

    ax = axes[0]
    ax.imshow(data, cmap=cmap, vmin=0, vmax=2, aspect="auto")
    ax.set_xticks(range(len(metrics)))
    ax.set_xticklabels(metrics, fontsize=9)
    ax.set_yticks(range(len(systems)))
    ax.set_yticklabels(systems, fontsize=9)
    label_text = {0: "Not\nreported", 1: "Partial", 2: "Reported"}
    for i in range(data.shape[0]):
        for j in range(data.shape[1]):
            ax.text(j, i, label_text[data[i, j]], ha="center", va="center", fontsize=8)
    ax.set_title("Field-Evaluation Metrics Reported")
    ax.set_xticks(np.arange(-0.5, len(metrics)), minor=True)
    ax.set_yticks(np.arange(-0.5, len(systems)), minor=True)
    ax.grid(which="minor", color="white", linewidth=2)
    ax.tick_params(which="both", length=0)
    for spine in ax.spines.values():
        spine.set_visible(False)

    # ------------------------------------------------------------------
    # Panel 2: wireless range comparison (log scale)
    # ------------------------------------------------------------------
    ax2 = axes[1]
    labels = ["Typical Wi-Fi-\ntethered design\n(reference, ~30-50 m)",
              "Aquora\nXBee Pro S1\n(measured)",
              "System C\nLoRa (reported)"]
    low = [30, 160, 4000]
    high = [50, 180, 4000]
    mid = [(a + b) / 2 for a, b in zip(low, high)]
    err = [(b - a) / 2 for a, b in zip(low, high)]
    colors = ["tab:gray", "tab:green", "tab:blue"]

    bars = ax2.bar(labels, mid, yerr=err, color=colors, edgecolor="black",
                    capsize=4, ecolor="black")
    ax2.set_yscale("log")
    ax2.set_ylim(10, 10000)
    ax2.set_ylabel("Max line-of-sight range (m, log scale)")
    ax2.set_title("Wireless Range vs. Reference Designs")
    for b, lo, hi in zip(bars, low, high):
        label = f"{lo} m" if lo == hi else f"{lo}-{hi} m"
        ax2.text(b.get_x() + b.get_width() / 2, hi * 1.4, label,
                 ha="center", fontsize=9)
    ax2.annotate("~4-6x typical\nWi-Fi-tethered range",
                 xy=(1, 180), xytext=(0.15, 900),
                 arrowprops=dict(arrowstyle="->", color="gray"),
                 fontsize=8, color="dimgray")
    ax2.grid(True, axis="y", alpha=0.3)

    fig.suptitle("Benchmarking Aquora Against Reviewed Smart-Irrigation Systems")
    fig.tight_layout()
    fig.savefig(f"{OUT}/09_literature_comparison.png", dpi=150)
    plt.close(fig)


if __name__ == "__main__":
    plot_literature_comparison()
    print(f"Wrote 09_literature_comparison.png to {OUT}/")

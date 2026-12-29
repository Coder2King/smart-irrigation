/*
 * config.h — ESP8266 Gateway configuration
 * Fill in every YOUR_... value before building.
 *
 * ═══════════════════════════════════════════════════════════════════════════
 *  COMPLETE WIRING — ESP8266 NodeMCU v2 (Gateway)
 * ═══════════════════════════════════════════════════════════════════════════
 *
 *  The ESP8266 is ONLY connected to the XBee module via the XBee connector.
 *  All sensors and relays are wired directly to the ESP32 field node.
 *
 *  POWER
 *  ────────────────────────────────────────────────────────────────────────
 *  NodeMCU 3V3  → XBee connector VCC  (XBee module runs at 3.3 V)
 *  NodeMCU GND  → XBee connector GND
 *
 *  XBee CONNECTOR (SoftwareSerial)
 *  ────────────────────────────────────────────────────────────────────────
 *  D5  (GPIO14) ← XBee connector DOUT  (XBee TX → ESP8266 RX)
 *  D6  (GPIO12) → XBee connector DIN   (ESP8266 TX → XBee RX)
 *
 *  ALL OTHER PINS: NOT CONNECTED
 *  The ESP8266 handles only WiFi ↔ Firebase and XBee serial bridge.
 *  Sensors, relays, and the resistive water level sensor are on the ESP32.
 *
 * ═══════════════════════════════════════════════════════════════════════════
 */
#pragma once

// ── WiFi ──────────────────────────────────────────────────────────────────────
#define WIFI_SSID       "YOUR_WIFI_NAME"
#define WIFI_PASSWORD   "YOUR_WIFI_PASSWORD"

// ── Firebase ──────────────────────────────────────────────────────────────────
// Firebase Console → Project Settings → General → Web API Key
// (same value as the `web` apiKey in lib/firebase_options.dart — not secret)
#define FIREBASE_API_KEY      "YOUR_FIREBASE_WEB_API_KEY"

// Firebase Console → Realtime Database → Data tab → URL at the top
// (same value as databaseURL in lib/firebase_options.dart — not secret)
#define FIREBASE_DATABASE_URL "https://YOUR_PROJECT-default-rtdb.REGION.firebasedatabase.app"

// Firebase Console → Project Settings → Service Accounts → Database Secrets
// ⚠ THIS ONE IS SECRET — grants admin access to your whole database.
// Do NOT commit this value to a public repo.
#define DATABASE_SECRET       "YOUR_DATABASE_SECRET"

// ── XBee (ESP8266 SoftwareSerial via XBee connector) ─────────────────────────
#define PIN_XBEE_RX    5   // D1 (GPIO5) ← XBee DOUT  (XBee connector)
#define PIN_XBEE_TX    4   // D2 (GPIO4) → XBee DIN   (XBee connector)
#define XBEE_BAUD     9600  // must match XBee BD parameter (set in XCTU)

// ── EEPROM layout (do not change — offsets are fixed) ─────────────────────────
#define EEPROM_SIZE            200
#define EEPROM_ADDR_UID          0   // 1 byte length + up to 128 bytes UID string
#define EEPROM_ADDR_MONTH      129   // 8 bytes  "YYYY-MM\0"
#define EEPROM_ADDR_LITRES     137   // 8 bytes  double (total litres this month)
#define EEPROM_ADDR_DAY        145   // 11 bytes "YYYY-MM-DD\0"
#define EEPROM_ADDR_DAY_LITRES 156   // 8 bytes  double (total litres today)

// ── Billing (must match app_constants.dart kWaterTariff) ──────────────────────
#define WATER_TARIFF_PER_M3   2.20   // RM per m³

// ── NTP ───────────────────────────────────────────────────────────────────────
#define NTP_UTC_OFFSET_SEC  (8 * 3600)   // UTC+8 Malaysia Standard Time

// ── Timing ────────────────────────────────────────────────────────────────────
#define COMMAND_POLL_MS    2000   // poll Firebase for commands/schedules every 2 s
#define CMD_FORWARD_MS     1500   // forward commands to ESP32 every 1.5 s

// History snapshots: pushing every 5 s telemetry packet would flood the
// dashboard's limitToLast(30) graph with one minute of data — sample slower.
#define HISTORY_INTERVAL_MS       60000UL   // push a telemetry/history entry every 60 s
#define BILLING_SAVE_INTERVAL_MS  60000UL   // persist billing totals (EEPROM + Firebase) every 60 s

// While a watering session is active, refresh its watering_history record
// with the running volume/duration this often so the app shows live progress.
#define WATERING_LIVE_UPDATE_MS   15000UL   // update the in-progress record every 15 s

// Safety cap for volume/moisture schedules — stops the pump even if the
// target is never reached (sensor fault, empty tank, etc.).
#define SCHEDULE_DEFAULT_MAX_MS   (30UL * 60UL * 1000UL)   // 30 minutes

// Must match SEND_INTERVAL_MS in ESP32 node config.h
#define NODE_PACKET_INTERVAL_S   3.0    // seconds between ESP32 telemetry packets
#define NODE_TIMEOUT_MS         15000   // mark ESP32 offline if no packet in 15 s

// ── Sensor calibration (set in-app, polled from Firebase) ────────────────────
// Recalibrated flow is clamped to the same physical range as the ESP32's
// onboard FLOW_MAX_LPM (YF-S401 datasheet operating range is 0.3-6.0 L/min).
#define FLOW_MAX_LPM         6.0
#define MAX_TANK_CAL_POINTS  10

// ── XBee link-quality (RSSI) polling ──────────────────────────────────────────
// Briefly enters AT command mode on the XBee SoftwareSerial link to read the
// last-received signal strength (ATDB). Interrupts telemetry relay for ~1-2s,
// so this is polled far less often than telemetry/commands.
#define RSSI_POLL_MS  30000UL

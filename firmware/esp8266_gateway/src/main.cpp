/*
 * ESP8266 Gateway — production firmware (single zone)
 *
 * Bridges the ESP32 field node (XBee, JSON telemetry/command packets) and
 * Firebase RTDB (WiFi): relays live telemetry + periodic history snapshots,
 * accumulates monthly water usage into a billing estimate, executes
 * irrigation schedules created in the app, and forwards manual/auto/schedule
 * pump commands back to the field node.
 *
 * SETUP — before first flash:
 *   1. Fill in esp8266_gateway/include/config.h (WiFi + Firebase + tariff)
 *   2. First boot only: open Serial Monitor, in the app go to
 *      Settings -> Link new device, type the 6-digit code when prompted.
 *      The UID is then saved to EEPROM so later reboots skip pairing.
 */

#include <Arduino.h>
#include <ESP8266WiFi.h>
#include <SoftwareSerial.h>
#include <EEPROM.h>
#include <time.h>
#include <ArduinoJson.h>
#include <Firebase_ESP_Client.h>
#include "addons/TokenHelper.h"
#include "config.h"

SoftwareSerial XBeeSerial(PIN_XBEE_RX, PIN_XBEE_TX);

FirebaseData   fbdo;
FirebaseAuth   fbAuth;
FirebaseConfig fbConfig;

String userUID = "";

// ── Schedule run bookkeeping ──────────────────────────────────────────────────
enum RunStopType { STOP_DURATION, STOP_VOLUME, STOP_MOISTURE };

struct ActiveRun {
  bool          active            = false;
  String        scheduleId;
  RunStopType   stopType          = STOP_DURATION;
  unsigned long startMs           = 0;
  unsigned long maxDurationMs     = 0;
  double        targetLiters      = 0;
  double        volumeDeliveredL  = 0;
  double        targetMoisturePct = 0;
};
ActiveRun activeRun;

#define MAX_SCHEDULE_GUARDS 12
struct ScheduleGuard { String id; String lastTriggerDate; };
ScheduleGuard scheduleGuards[MAX_SCHEDULE_GUARDS];
int scheduleGuardCount = 0;

String getLastTriggerDate(const String &id) {
  for (int i = 0; i < scheduleGuardCount; i++)
    if (scheduleGuards[i].id == id) return scheduleGuards[i].lastTriggerDate;
  return "";
}
void setLastTriggerDate(const String &id, const String &date) {
  for (int i = 0; i < scheduleGuardCount; i++) {
    if (scheduleGuards[i].id == id) { scheduleGuards[i].lastTriggerDate = date; return; }
  }
  if (scheduleGuardCount < MAX_SCHEDULE_GUARDS) scheduleGuards[scheduleGuardCount++] = {id, date};
}

// ── Latest telemetry ──────────────────────────────────────────────────────────
double lastSoil       = 0;
double lastFlow       = 0;
bool   lastPump       = false;
bool   lastPumpTimeout = false;
double lastTemp       = 0;
double lastHumidity   = 0;
double lastTank       = 0;
double lastTankLiters = 0;
bool   haveTelemetry  = false;

unsigned long lastTelemetryMs   = 0;
unsigned long lastHistoryPushMs = 0;

// ── XBee link quality (RSSI, polled separately via AT command mode) ──────────
double        lastRssiDbm    = 0;
bool          haveRssi       = false;
unsigned long lastRssiPollMs = 0;

// ── Sensor calibration (app-driven, polled from Firebase) ────────────────────
struct TankCalPoint { int raw; double liters; };
TankCalPoint tankCalPoints[MAX_TANK_CAL_POINTS];
int    tankCalCount   = 0;
double tankCapacityL  = 0.0;

bool   haveFlowCal        = false;
double flowPulsesPerLitre = 0.0;

bool   haveSoilCal   = false;
double soilCalDryRaw = 0.0;
double soilCalWetRaw = 0.0;

// Latest raw ADC readings, relayed to the app so the calibration wizards can
// show a live value (-1 = not yet received from the ESP32).
int lastTankRaw = -1;
int lastSoilRaw = -1;

// ── Watering-history session tracking (pump ON/OFF transitions) ──────────────
bool          wateringSessionActive = false;
unsigned long wateringStartMs       = 0;
double        wateringStartEpochMs  = 0;
double        wateringStartMoisture = 0;
double        wateringVolumeL       = 0;
String        wateringTrigger       = "";
String        wateringScheduleId    = "";
String        wateringEventKey      = "";
unsigned long wateringLastUpdateMs  = 0;

// ── Billing accumulator ───────────────────────────────────────────────────────
String billingMonth  = "";
double billingLiters = 0.0;
unsigned long lastBillingSaveMs = 0;

// ── Daily billing accumulator ─────────────────────────────────────────────────
String billingDay       = "";
double billingDayLiters = 0.0;

// ── Commands cache ────────────────────────────────────────────────────────────
bool   cmdAutoMode = true;
bool   haveDryWet  = false;
double cmdDry = 0, cmdWet = 0;
bool   cmdPump = false;

// Weather-aware irrigation: app writes these when rain is forecast today.
bool   cmdWeatherSkip     = false;
String cmdWeatherSkipDate = "";

unsigned long lastCommandPollMs = 0;
unsigned long lastCmdForwardMs  = 0;

String xbeeRxBuf = "";

// =============================================================================
// EEPROM helpers
// =============================================================================
String loadUidFromEeprom() {
  uint8_t len = EEPROM.read(EEPROM_ADDR_UID);
  if (len == 0 || len > 128) return "";
  String uid;
  uid.reserve(len);
  for (uint8_t i = 0; i < len; i++) uid += (char)EEPROM.read(EEPROM_ADDR_UID + 1 + i);
  return uid;
}

void saveUidToEeprom(const String &uid) {
  uint8_t len = (uid.length() > 128) ? 128 : (uint8_t)uid.length();
  EEPROM.write(EEPROM_ADDR_UID, len);
  for (uint8_t i = 0; i < len; i++) EEPROM.write(EEPROM_ADDR_UID + 1 + i, uid[i]);
  EEPROM.commit();
}

String loadMonthFromEeprom() {
  char buf[9];
  for (int i = 0; i < 8; i++) buf[i] = (char)EEPROM.read(EEPROM_ADDR_MONTH + i);
  buf[8] = '\0';
  String s(buf);
  if (s.length() != 7 || s[4] != '-') return "";
  return s;
}

void saveMonthToEeprom(const String &month) {
  for (int i = 0; i < 8; i++)
    EEPROM.write(EEPROM_ADDR_MONTH + i, (i < (int)month.length()) ? month[i] : '\0');
  EEPROM.commit();
}

double loadLitresFromEeprom() {
  double v = 0;
  EEPROM.get(EEPROM_ADDR_LITRES, v);
  if (isnan(v) || v < 0 || v > 1.0e9) return 0;
  return v;
}

void saveLitresToEeprom(double v) {
  EEPROM.put(EEPROM_ADDR_LITRES, v);
  EEPROM.commit();
}

String loadDayFromEeprom() {
  char buf[12];
  for (int i = 0; i < 11; i++) buf[i] = (char)EEPROM.read(EEPROM_ADDR_DAY + i);
  buf[11] = '\0';
  String s(buf);
  if (s.length() != 10 || s[4] != '-' || s[7] != '-') return "";
  return s;
}

void saveDayToEeprom(const String &date) {
  for (int i = 0; i < 11; i++)
    EEPROM.write(EEPROM_ADDR_DAY + i, (i < (int)date.length()) ? date[i] : '\0');
  EEPROM.commit();
}

double loadDayLitresFromEeprom() {
  double v = 0;
  EEPROM.get(EEPROM_ADDR_DAY_LITRES, v);
  if (isnan(v) || v < 0 || v > 1.0e9) return 0;
  return v;
}

void saveDayLitresToEeprom(double v) {
  EEPROM.put(EEPROM_ADDR_DAY_LITRES, v);
  EEPROM.commit();
}

// =============================================================================
// WiFi / Firebase / pairing
// =============================================================================
bool connectWiFi() {
  if (WiFi.status() == WL_CONNECTED) return true;

  Serial.print("Connecting to '" WIFI_SSID "'");
  WiFi.mode(WIFI_STA);
  WiFi.begin(WIFI_SSID, WIFI_PASSWORD);

  for (int i = 0; i < 30 && WiFi.status() != WL_CONNECTED; i++) {
    delay(500);
    Serial.print('.');
  }
  if (WiFi.status() == WL_CONNECTED) {
    Serial.println("  IP: " + WiFi.localIP().toString());
    return true;
  }
  Serial.println("  FAILED");
  return false;
}

void initFirebase() {
  fbConfig.api_key      = FIREBASE_API_KEY;
  fbConfig.database_url = FIREBASE_DATABASE_URL;
  fbConfig.signer.tokens.legacy_token = DATABASE_SECRET;
  fbConfig.token_status_callback      = tokenStatusCallback;

  Firebase.begin(&fbConfig, &fbAuth);
  Firebase.reconnectWiFi(true);

  Serial.print("Waiting for Firebase");
  unsigned long t = millis();
  while (!Firebase.ready() && millis() - t < 12000) {
    delay(300);
    Serial.print('.');
  }
  Serial.println(Firebase.ready() ? "  ready." : "  not ready (offline?).");
}

void runPairing() {
  Serial.println("=============================================");
  Serial.println("  PAIRING — no account linked yet");
  Serial.println("  1. In the app: Settings -> Link new device");
  Serial.println("  2. Type the 6-digit code shown there and press Enter");
  Serial.println("=============================================");

  while (true) {
    Serial.print("\nEnter 6-digit pairing code: ");
    while (!Serial.available()) {
      connectWiFi();
      delay(200);
    }
    String code = Serial.readStringUntil('\n');
    code.trim();
    Serial.println(code);

    if (code.length() != 6) {
      Serial.println("  Not a 6-digit code. Try again.");
      continue;
    }

    String path = "device_pairing/" + code;
    if (!Firebase.RTDB.getJSON(&fbdo, path.c_str())) {
      Serial.println("  Firebase error: " + fbdo.errorReason());
      continue;
    }

    FirebaseJson     json;
    FirebaseJsonData d;
    json.setJsonData(fbdo.jsonString());

    json.get(d, "uid");
    if (!d.success || d.stringValue.isEmpty()) {
      Serial.println("  Code not found. Generate a new one in the app.");
      continue;
    }
    String uid = d.stringValue.c_str();

    json.get(d, "status");
    String status = d.success ? d.stringValue.c_str() : "";
    if (status == "active") {
      Serial.println("  Code already used. Generate a new one in the app.");
      continue;
    }
    if (status != "pending") {
      Serial.println("  Unexpected status '" + status + "'. Try again.");
      continue;
    }

    if (!Firebase.RTDB.setString(&fbdo, (path + "/status").c_str(), "active")) {
      Serial.println("  Could not claim code: " + fbdo.errorReason());
      continue;
    }

    userUID = uid;
    Serial.println("  PAIRED. UID: " + userUID);
    return;
  }
}

// =============================================================================
// Time / billing helpers
// =============================================================================
bool timeIsSynced() {
  return time(nullptr) > 1700000000L;
}

String currentYearMonth() {
  time_t now = time(nullptr);
  struct tm tmNow;
  localtime_r(&now, &tmNow);
  char buf[8];
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wformat-truncation"
  snprintf(buf, sizeof(buf), "%04d-%02d", tmNow.tm_year + 1900, tmNow.tm_mon + 1);
#pragma GCC diagnostic pop
  return String(buf);
}

String currentDate() {
  time_t now = time(nullptr);
  struct tm tmNow;
  localtime_r(&now, &tmNow);
  char buf[11];
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wformat-truncation"
  snprintf(buf, sizeof(buf), "%04d-%02d-%02d", tmNow.tm_year + 1900, tmNow.tm_mon + 1, tmNow.tm_mday);
#pragma GCC diagnostic pop
  return String(buf);
}

// time(nullptr) already returns true UTC epoch seconds — configTime()'s
// NTP_UTC_OFFSET_SEC only shifts what localtime_r() reports (used for
// nowHHMM/currentDate() below), it is NOT baked into time() itself. This
// matches the `timestamp/.sv` (ServerValue.TIMESTAMP) fields used elsewhere
// in the app, so watering_history start/end times render correctly in the
// app's local timezone.
double utcEpochMs() {
  if (!timeIsSynced()) return 0;
  return (double)time(nullptr) * 1000.0;
}

void pushBilling(const String &month, double liters) {
  double cubicMeters   = liters / 1000.0;
  double estimatedBill = cubicMeters * WATER_TARIFF_PER_M3;

  FirebaseJson json;
  json.set("liters_total",   liters);
  json.set("cubic_meters",   cubicMeters);
  json.set("estimated_bill", estimatedBill);

  String path = "users/" + userUID + "/billing/monthly/" + month;
  if (!Firebase.RTDB.setJSON(&fbdo, path.c_str(), &json)) {
    Serial.println("  billing push error: " + fbdo.errorReason());
  }
}

void pushBillingDaily(const String &date, double liters) {
  double cubicMeters   = liters / 1000.0;
  double estimatedBill = cubicMeters * WATER_TARIFF_PER_M3;

  FirebaseJson json;
  json.set("liters_total",   liters);
  json.set("cubic_meters",   cubicMeters);
  json.set("estimated_bill", estimatedBill);

  String path = "users/" + userUID + "/billing/daily/" + date;
  if (!Firebase.RTDB.setJSON(&fbdo, path.c_str(), &json)) {
    Serial.println("  daily billing push error: " + fbdo.errorReason());
  }
}

void saveBillingProgress() {
  saveLitresToEeprom(billingLiters);
  pushBilling(billingMonth, billingLiters);

  saveDayLitresToEeprom(billingDayLiters);
  pushBillingDaily(billingDay, billingDayLiters);
}

// EEPROM only caches the running monthly/daily totals locally (see
// saveBillingProgress above). If this device's EEPROM gets erased or it's
// swapped/repaired into a different gateway, the local cache is gone — but
// Firebase still has the totals from the last push, since saveBillingProgress
// runs every BILLING_SAVE_INTERVAL_MS. Pull those back down at boot so billing
// continues instead of resetting to 0.
void loadBillingFromFirebase() {
  billingMonth     = loadMonthFromEeprom();
  billingLiters    = loadLitresFromEeprom();
  billingDay       = loadDayFromEeprom();
  billingDayLiters = loadDayLitresFromEeprom();

  // Without NTP, currentYearMonth()/currentDate() aren't meaningful — leave
  // the EEPROM values as-is; checkBillingMonthRollover/DayRollover in loop()
  // will reconcile once time syncs.
  if (!timeIsSynced()) return;

  String nowMonth = currentYearMonth();
  billingMonth = nowMonth;
  String monthPath = "users/" + userUID + "/billing/monthly/" + nowMonth + "/liters_total";
  if (Firebase.RTDB.getDouble(&fbdo, monthPath.c_str())) {
    double v = fbdo.to<double>();
    if (!isnan(v) && v >= 0 && v <= 1.0e9) {
      billingLiters = v;
      Serial.println("Restored monthly billing from Firebase: " + String(billingLiters, 3) + " L");
    }
  }
  saveMonthToEeprom(billingMonth);
  saveLitresToEeprom(billingLiters);

  String nowDate = currentDate();
  billingDay = nowDate;
  String dayPath = "users/" + userUID + "/billing/daily/" + nowDate + "/liters_total";
  if (Firebase.RTDB.getDouble(&fbdo, dayPath.c_str())) {
    double v = fbdo.to<double>();
    if (!isnan(v) && v >= 0 && v <= 1.0e9) {
      billingDayLiters = v;
      Serial.println("Restored daily billing from Firebase: " + String(billingDayLiters, 3) + " L");
    }
  }
  saveDayToEeprom(billingDay);
  saveDayLitresToEeprom(billingDayLiters);
}

void checkBillingMonthRollover() {
  if (!timeIsSynced()) return;
  String nowMonth = currentYearMonth();
  if (nowMonth.length() != 7 || nowMonth == billingMonth) return;

  if (billingMonth.length() == 7) {
    Serial.println("Billing month rollover: " + billingMonth + " -> " + nowMonth);
    pushBilling(billingMonth, billingLiters);
  }

  billingMonth  = nowMonth;
  billingLiters = 0.0;
  saveMonthToEeprom(billingMonth);
  saveLitresToEeprom(billingLiters);
  pushBilling(billingMonth, billingLiters);
}

void checkBillingDayRollover() {
  if (!timeIsSynced()) return;
  String nowDate = currentDate();
  if (nowDate.length() != 10 || nowDate == billingDay) return;

  if (billingDay.length() == 10) {
    Serial.println("Billing day rollover: " + billingDay + " -> " + nowDate);
    pushBillingDaily(billingDay, billingDayLiters);
  }

  billingDay       = nowDate;
  billingDayLiters = 0.0;
  saveDayToEeprom(billingDay);
  saveDayLitresToEeprom(billingDayLiters);
  pushBillingDaily(billingDay, billingDayLiters);
}

// =============================================================================
// Sensor calibration (app-driven — written by the app, polled here)
// =============================================================================
void pollCalibration() {
  String path = "users/" + userUID + "/config/calibration";
  if (!Firebase.RTDB.getJSON(&fbdo, path.c_str()) || fbdo.dataType() != "json") return;

  FirebaseJson &json = fbdo.jsonObject();
  FirebaseJsonData d;

  if (json.get(d, "tank/capacity_l") && d.success && d.doubleValue > 0)
    tankCapacityL = d.doubleValue;

  if (json.get(d, "tank/points") && d.success && d.type == "array") {
    FirebaseJsonArray arr;
    d.getArray(arr);
    int n = (int)arr.size();
    if (n > MAX_TANK_CAL_POINTS) n = MAX_TANK_CAL_POINTS;
    for (int i = 0; i < n; i++) {
      FirebaseJsonData pd;
      arr.get(pd, i);
      FirebaseJson point;
      point.setJsonData(pd.stringValue);
      FirebaseJsonData rd, ld;
      point.get(rd, "raw");
      point.get(ld, "liters");
      tankCalPoints[i].raw    = rd.success ? rd.intValue    : 0;
      tankCalPoints[i].liters = ld.success ? ld.doubleValue : 0.0;
    }
    tankCalCount = n;
  }

  if (json.get(d, "flow1/pulses_per_litre") && d.success && d.doubleValue > 0) {
    flowPulsesPerLitre = d.doubleValue;
    haveFlowCal        = true;
  }

  FirebaseJsonData dryD, wetD;
  bool hasDry = json.get(dryD, "soil1/dry_raw") && dryD.success;
  bool hasWet = json.get(wetD, "soil1/wet_raw") && wetD.success;
  if (hasDry && hasWet && dryD.doubleValue != wetD.doubleValue) {
    soilCalDryRaw = dryD.doubleValue;
    soilCalWetRaw = wetD.doubleValue;
    haveSoilCal   = true;
  }
}

// Piecewise-linear interpolation over the app-recorded {raw, liters} points
// (expected sorted ascending by raw — the calibration wizard records them in
// that order). Returns the tank percentage and sets outLiters, or returns -1
// if no usable calibration is stored (caller should fall back to the ESP32's
// onboard TANK_RAW_EMPTY/FULL mapping).
double tankPctFromRaw(int raw, double &outLiters) {
  if (tankCalCount < 2 || tankCapacityL <= 0) return -1;

  if (raw <= tankCalPoints[0].raw) {
    outLiters = tankCalPoints[0].liters;
  } else if (raw >= tankCalPoints[tankCalCount - 1].raw) {
    outLiters = tankCalPoints[tankCalCount - 1].liters;
  } else {
    outLiters = tankCalPoints[tankCalCount - 1].liters;
    for (int i = 0; i < tankCalCount - 1; i++) {
      int r0 = tankCalPoints[i].raw, r1 = tankCalPoints[i + 1].raw;
      if (raw >= r0 && raw <= r1) {
        double l0 = tankCalPoints[i].liters, l1 = tankCalPoints[i + 1].liters;
        double t  = (r1 == r0) ? 0.0 : (double)(raw - r0) / (double)(r1 - r0);
        outLiters = l0 + t * (l1 - l0);
        break;
      }
    }
  }

  outLiters = constrain(outLiters, 0.0, tankCapacityL);
  return (outLiters / tankCapacityL) * 100.0;
}

// Linear interpolation between the app-recorded dry/wet raw points (0%/100%),
// mirroring the ESP32's onboard SOIL_RAW_DRY/SOIL_RAW_WET map(). Returns -1 if
// no calibration is stored (caller falls back to the ESP32's onboard mapping).
double soilPctFromRaw(int raw) {
  if (!haveSoilCal) return -1;
  double pct = (raw - soilCalDryRaw) / (soilCalWetRaw - soilCalDryRaw) * 100.0;
  return constrain(pct, 0.0, 100.0);
}

// =============================================================================
// XBee link quality (RSSI)
// =============================================================================
// Briefly drops out of transparent mode to read the last-received signal
// strength via the ATDB command, then returns to transparent mode. A failed
// or garbled exchange leaves lastRssiDbm at its previous value.
bool pollXbeeRssi() {
  while (XBeeSerial.available()) XBeeSerial.read();  // flush

  // XBee requires ~1s of silence on the line before it will recognise "+++".
  delay(1200);
  XBeeSerial.print("+++");

  String resp = "";
  unsigned long start = millis();
  while (millis() - start < 1500) {
    if (XBeeSerial.available()) {
      resp += (char)XBeeSerial.read();
      if (resp.endsWith("OK\r")) break;
    }
  }
  if (!resp.endsWith("OK\r")) return false;  // didn't enter command mode — bail

  XBeeSerial.print("ATDB\r");
  resp = "";
  start = millis();
  while (millis() - start < 1000) {
    if (XBeeSerial.available()) {
      char c = (char)XBeeSerial.read();
      if (c == '\r') break;
      resp += c;
    }
  }

  long rssiMag = strtol(resp.c_str(), nullptr, 16);
  bool ok = (resp.length() > 0 && rssiMag > 0 && rssiMag < 128);
  if (ok) {
    lastRssiDbm = -(double)rssiMag;
    haveRssi    = true;
  }

  XBeeSerial.print("ATCN\r");  // exit command mode, back to transparent
  delay(50);
  while (XBeeSerial.available()) XBeeSerial.read();

  return ok;
}

// =============================================================================
// Telemetry relay
// =============================================================================
void pushLatestTelemetry() {
  FirebaseJson json;
  json.set("soil1_pct",        lastSoil);
  json.set("flow1_lpm",        lastFlow);
  json.set("pump1_state",      lastPump);
  json.set("pump1_timeout",    lastPumpTimeout);
  json.set("temp_c",           lastTemp);
  json.set("humidity_pct",     lastHumidity);
  json.set("tank_level_pct",   lastTank);
  json.set("tank_level_liters", lastTankLiters);
  if (haveRssi) json.set("xbee_rssi_dbm", lastRssiDbm);
  if (lastTankRaw >= 0) json.set("tank_raw", lastTankRaw);
  if (lastSoilRaw >= 0) json.set("soil1_raw", lastSoilRaw);
  json.set("timestamp/.sv",  "timestamp");

  String path = "users/" + userUID + "/telemetry/latest";
  if (!Firebase.RTDB.setJSON(&fbdo, path.c_str(), &json)) {
    Serial.println("  telemetry push error: " + fbdo.errorReason());
  }
}

void pushHistorySnapshot() {
  FirebaseJson json;
  json.set("soil1_pct",        lastSoil);
  json.set("flow1_lpm",        lastFlow);
  json.set("pump1_state",      lastPump);
  json.set("temp_c",           lastTemp);
  json.set("humidity_pct",     lastHumidity);
  json.set("tank_level_pct",   lastTank);
  json.set("tank_level_liters", lastTankLiters);
  if (haveRssi) json.set("xbee_rssi_dbm", lastRssiDbm);
  json.set("timestamp/.sv",  "timestamp");

  String path = "users/" + userUID + "/telemetry/history";
  if (!Firebase.RTDB.pushJSON(&fbdo, path.c_str(), &json)) {
    Serial.println("  history push error: " + fbdo.errorReason());
  }
}

// Pushes a new in-progress watering-history record the moment the pump turns
// ON, so the session shows up in the app immediately instead of only once it
// finishes. The generated push key is reused by updateWateringEvent() to keep
// refreshing the same record as the session progresses.
void pushWateringEventStart() {
  FirebaseJson json;
  json.set("start_time",         wateringStartEpochMs);
  json.set("end_time",           wateringStartEpochMs);
  json.set("duration_s",         0.0);
  json.set("start_moisture_pct", wateringStartMoisture);
  json.set("end_moisture_pct",   wateringStartMoisture);
  json.set("volume_l",           0.0);
  json.set("trigger",            wateringTrigger);
  json.set("ongoing",            true);
  if (wateringScheduleId.length() > 0) json.set("schedule_id", wateringScheduleId);

  String path = "users/" + userUID + "/watering_history";
  if (Firebase.RTDB.pushJSON(&fbdo, path.c_str(), &json)) {
    wateringEventKey = fbdo.pushName();
  } else {
    wateringEventKey = "";
    Serial.println("  watering history push error: " + fbdo.errorReason());
  }
}

// Refreshes the in-progress record with the running totals. Called
// periodically while the session is active, and once more with
// ongoing=false when the pump transitions OFF.
void updateWateringEvent(double endMoisturePct, bool ongoing) {
  if (wateringEventKey.length() == 0) return;

  FirebaseJson json;
  json.set("end_time",         utcEpochMs());
  json.set("duration_s",       (millis() - wateringStartMs) / 1000.0);
  json.set("end_moisture_pct", endMoisturePct);
  json.set("volume_l",         wateringVolumeL);
  json.set("ongoing",          ongoing);

  String path = "users/" + userUID + "/watering_history/" + wateringEventKey;
  if (!Firebase.RTDB.updateNode(&fbdo, path.c_str(), &json)) {
    Serial.println("  watering history update error: " + fbdo.errorReason());
  }
}

void handleTelemetryLine(const String &line) {
  JsonDocument doc;
  if (deserializeJson(doc, line) || doc["t"] != "D") return;

  Serial.println("\n[RX] " + line);

  unsigned long now = millis();
  double dtMin = (lastTelemetryMs == 0) ? (NODE_PACKET_INTERVAL_S / 60.0)
                                        : (now - lastTelemetryMs) / 60000.0;
  lastTelemetryMs = now;

  double newSoil = doc["s1"] | 0.0;
  bool   newPump = doc["p1"] | false;
  lastPumpTimeout = doc["p1_to"] | false;
  lastTemp       = doc["tc"] | 0.0;
  lastHumidity   = doc["h"]  | 0.0;
  haveTelemetry  = true;

  // --- Soil moisture: use app-recorded dry/wet calibration if available,
  // else fall back to the ESP32's onboard SOIL_RAW_DRY/WET mapping ---
  int soilRawVal = doc["s1_raw"] | -1;
  if (soilRawVal >= 0) {
    lastSoilRaw = soilRawVal;
    double calPct = soilPctFromRaw(soilRawVal);
    if (calPct >= 0) newSoil = calPct;
  }

  // --- Tank level: use app-recorded calibration if available, else fall
  // back to the ESP32's onboard TANK_RAW_EMPTY/FULL mapping ---
  double newTank       = doc["tank"] | 0.0;
  double newTankLiters = 0.0;
  int    tankRawVal    = doc["tank_raw"] | -1;
  if (tankRawVal >= 0) {
    lastTankRaw = tankRawVal;
    double calLiters;
    double calPct = tankPctFromRaw(tankRawVal, calLiters);
    if (calPct >= 0) {
      newTank       = calPct;
      newTankLiters = calLiters;
    } else if (tankCapacityL > 0) {
      newTankLiters = newTank / 100.0 * tankCapacityL;
    }
  }

  // --- Flow: use app-recorded pulses-per-litre if available, else fall back
  // to the ESP32's onboard FLOW_PULSES_PER_LITRE constant ---
  double newFlow   = doc["f1"]   | 0.0;
  double f1Pulses  = doc["f1_p"] | 0.0;
  double f1DtMs    = doc["f1_dt"] | 0.0;
  if (haveFlowCal && flowPulsesPerLitre > 0 && f1DtMs > 0) {
    double minutes = f1DtMs / 60000.0;
    newFlow = constrain((f1Pulses / flowPulsesPerLitre) / minutes, 0.0, (double)FLOW_MAX_LPM);
  }

  billingLiters    += newFlow * dtMin;
  billingDayLiters += newFlow * dtMin;

  if (activeRun.active && activeRun.stopType == STOP_VOLUME)
    activeRun.volumeDeliveredL += newFlow * dtMin;

  // --- Watering-history session tracking (pump ON/OFF transitions) ---
  // OFF->ON starts a new session and immediately pushes a placeholder record
  // (ongoing=true) so it appears in the app right away. While the pump stays
  // on, the same record is periodically refreshed with the running volume/
  // duration. ON->OFF does a final update and closes the session out.
  if (wateringSessionActive) wateringVolumeL += newFlow * dtMin;

  if (!lastPump && newPump) {
    wateringSessionActive = true;
    wateringStartMs       = now;
    wateringStartEpochMs  = utcEpochMs();
    wateringStartMoisture = newSoil;
    wateringVolumeL       = 0.0;
    if (activeRun.active) {
      wateringTrigger    = "schedule";
      wateringScheduleId = activeRun.scheduleId;
    } else if (cmdAutoMode) {
      wateringTrigger    = "auto";
      wateringScheduleId = "";
    } else {
      wateringTrigger    = "manual";
      wateringScheduleId = "";
    }
    pushWateringEventStart();
    wateringLastUpdateMs = now;
  } else if (!newPump && lastPump && wateringSessionActive) {
    updateWateringEvent(newSoil, false);
    wateringSessionActive = false;
  } else if (wateringSessionActive &&
             now - wateringLastUpdateMs >= WATERING_LIVE_UPDATE_MS) {
    updateWateringEvent(newSoil, true);
    wateringLastUpdateMs = now;
  }

  lastSoil       = newSoil;
  lastFlow       = newFlow;
  lastPump       = newPump;
  lastTank       = newTank;
  lastTankLiters = newTankLiters;

  pushLatestTelemetry();

  if (now - lastHistoryPushMs >= HISTORY_INTERVAL_MS) {
    lastHistoryPushMs = now;
    pushHistorySnapshot();
  }
  if (now - lastBillingSaveMs >= BILLING_SAVE_INTERVAL_MS) {
    lastBillingSaveMs = now;
    saveBillingProgress();
  }
}

void pollXBee() {
  while (XBeeSerial.available()) {
    char c = XBeeSerial.read();
    if (c == '\n') {
      xbeeRxBuf.trim();
      if (xbeeRxBuf.length() > 0) handleTelemetryLine(xbeeRxBuf);
      xbeeRxBuf = "";
    } else if (c != '\r') {
      xbeeRxBuf += c;
      if (xbeeRxBuf.length() > 256) xbeeRxBuf = "";
    }
  }
}

// =============================================================================
// Schedules
// =============================================================================
void startRun(const String &id, RunStopType stopType, unsigned long maxMs,
              double targetLiters, double targetMoisture) {
  activeRun.active            = true;
  activeRun.scheduleId        = id;
  activeRun.stopType          = stopType;
  activeRun.startMs           = millis();
  activeRun.maxDurationMs     = maxMs;
  activeRun.targetLiters      = targetLiters;
  activeRun.volumeDeliveredL  = 0.0;
  activeRun.targetMoisturePct = targetMoisture;
  Serial.println("Schedule '" + id + "' started on zone 1");
}

void updateActiveRun() {
  if (!activeRun.active) return;

  unsigned long now = millis();
  bool stop = (now - activeRun.startMs >= activeRun.maxDurationMs);
  if (!stop && haveTelemetry) {
    if (activeRun.stopType == STOP_VOLUME && activeRun.targetLiters > 0 &&
        activeRun.volumeDeliveredL >= activeRun.targetLiters)
      stop = true;
    else if (activeRun.stopType == STOP_MOISTURE && activeRun.targetMoisturePct > 0 &&
             lastSoil >= activeRun.targetMoisturePct)
      stop = true;
  }

  if (stop) {
    Serial.println("Schedule '" + activeRun.scheduleId + "' finished on zone 1");
    activeRun.active = false;
  }
}

void checkSchedules() {
  if (!timeIsSynced()) return;

  time_t nowEpoch = time(nullptr);
  struct tm tmNow;
  localtime_r(&nowEpoch, &tmNow);

  char hhmm[6];
  snprintf(hhmm, sizeof(hhmm), "%02d:%02d", tmNow.tm_hour, tmNow.tm_min);
  String nowHHMM(hhmm);

  char dateBuf[11];
#pragma GCC diagnostic push
#pragma GCC diagnostic ignored "-Wformat-truncation"
  snprintf(dateBuf, sizeof(dateBuf), "%04d-%02d-%02d",
           tmNow.tm_year + 1900, tmNow.tm_mon + 1, tmNow.tm_mday);
#pragma GCC diagnostic pop
  String today(dateBuf);

  int isoWday = (tmNow.tm_wday == 0) ? 6 : (tmNow.tm_wday - 1);

  String path = "users/" + userUID + "/schedules";
  if (!Firebase.RTDB.getJSON(&fbdo, path.c_str()) || fbdo.dataType() != "json") return;

  FirebaseJson &json = fbdo.jsonObject();
  FirebaseJsonData d;
  size_t count = json.iteratorBegin();

  for (size_t i = 0; i < count; i++) {
    int    itemType;
    String scheduleId, itemValue;
    json.iteratorGet(i, itemType, scheduleId, itemValue);
    if (itemType != FirebaseJson::JSON_OBJECT) continue;

    FirebaseJson item;
    item.setJsonData(itemValue);

    if (!(item.get(d, "active") && d.success && d.boolValue)) continue;

    // Rain expected today — app set the weather-skip flag for this date.
    if (cmdWeatherSkip && cmdWeatherSkipDate == today) {
      Serial.println("Schedule '" + scheduleId + "' skipped — rain expected today");
      continue;
    }

    // Skip schedules targeting a zone other than 1
    if (item.get(d, "zone") && d.success && d.intValue != 1) continue;

    if (activeRun.active) continue;

    String scheduledTime = "";
    if (item.get(d, "scheduled_time") && d.success) scheduledTime = d.stringValue;
    if (scheduledTime != nowHHMM) continue;
    if (getLastTriggerDate(scheduleId) == today) continue;

    bool isRepeating = false, matchesToday = false;
    if (item.get(d, "repeat_days") && d.success && d.type == "array") {
      FirebaseJsonArray arr;
      d.getArray(arr);
      for (size_t j = 0; j < arr.size(); j++) {
        FirebaseJsonData ed;
        arr.get(ed, j);
        if (ed.success) {
          isRepeating = true;
          if (ed.intValue == isoWday) matchesToday = true;
        }
      }
    }
    if (isRepeating && !matchesToday) continue;

    String typeStr = "time";
    if (item.get(d, "type") && d.success) typeStr = d.stringValue;

    int durationMin = 0;
    if (item.get(d, "duration_minutes") && d.success) durationMin = d.intValue;
    unsigned long maxMs = (durationMin > 0) ? (unsigned long)durationMin * 60000UL
                                            : SCHEDULE_DEFAULT_MAX_MS;

    RunStopType stopType  = STOP_DURATION;
    double targetLiters   = 0;
    double targetMoisture = 0;
    if (typeStr == "volume") {
      stopType = STOP_VOLUME;
      if (item.get(d, "target_liters") && d.success) targetLiters = d.doubleValue;
    } else if (typeStr == "moisture") {
      stopType = STOP_MOISTURE;
      if (item.get(d, "target_moisture") && d.success) targetMoisture = d.doubleValue;
    }

    startRun(scheduleId, stopType, maxMs, targetLiters, targetMoisture);
    setLastTriggerDate(scheduleId, today);
  }
  json.iteratorEnd();
}

// =============================================================================
// Commands
// =============================================================================
void pollCommands() {
  String path = "users/" + userUID + "/controls/thresholds";
  if (!Firebase.RTDB.getJSON(&fbdo, path.c_str()) || fbdo.dataType() != "json") return;

  FirebaseJson &json = fbdo.jsonObject();
  FirebaseJsonData d;

  if (json.get(d, "auto_mode") && d.success) cmdAutoMode = d.boolValue;
  if (json.get(d, "dry") && d.success)       { cmdDry = d.doubleValue; haveDryWet = true; }
  if (json.get(d, "wet") && d.success)       { cmdWet = d.doubleValue; haveDryWet = true; }
  if (json.get(d, "pump1") && d.success)     cmdPump = d.boolValue;
  if (json.get(d, "weather_skip") && d.success)      cmdWeatherSkip     = d.boolValue;
  if (json.get(d, "weather_skip_date") && d.success) cmdWeatherSkipDate = d.stringValue;
}

void sendCommand() {
  JsonDocument doc;
  doc["t"]    = "C";
  doc["auto"] = cmdAutoMode;
  if (haveDryWet) {
    doc["dry"] = cmdDry;
    doc["wet"] = cmdWet;
  }
  doc["p1"] = cmdPump;
  doc["o1"] = activeRun.active;

  String out;
  serializeJson(doc, out);
  XBeeSerial.println(out);

  Serial.println("[TX] " + out);
}

// =============================================================================
void setup() {
  Serial.begin(115200);
  EEPROM.begin(EEPROM_SIZE);
  XBeeSerial.begin(XBEE_BAUD, SWSERIAL_8N1, PIN_XBEE_RX, PIN_XBEE_TX, false, 256);
  delay(1000);

  Serial.println("\n=== ESP8266 Gateway — production firmware ===");

  if (!connectWiFi()) {
    Serial.println("WiFi failed — check WIFI_SSID / WIFI_PASSWORD. Rebooting in 5 s...");
    delay(5000);
    ESP.restart();
  }

  initFirebase();

  configTime(NTP_UTC_OFFSET_SEC, 0, "pool.ntp.org", "time.google.com");
  Serial.print("Waiting for NTP sync");
  unsigned long tStart = millis();
  while (!timeIsSynced() && millis() - tStart < 15000) {
    delay(300);
    Serial.print('.');
  }
  Serial.println(timeIsSynced() ? "  synced." : "  timed out (will keep retrying in background).");

  userUID = loadUidFromEeprom();
  if (userUID.length() > 0) {
    Serial.println("Loaded paired UID from EEPROM: " + userUID);
  } else {
    runPairing();
    saveUidToEeprom(userUID);
  }

  loadBillingFromFirebase();
  checkBillingMonthRollover();
  checkBillingDayRollover();

  unsigned long now = millis();
  lastCommandPollMs = now;
  lastCmdForwardMs  = now;
  lastRssiPollMs    = now;

  Serial.println("\nReady — listening for Field Node telemetry...");
}

void loop() {
  connectWiFi();

  pollXBee();
  updateActiveRun();
  checkBillingMonthRollover();
  checkBillingDayRollover();

  unsigned long now = millis();
  if (now - lastCommandPollMs >= COMMAND_POLL_MS) {
    lastCommandPollMs = now;
    pollCommands();
    pollCalibration();
    checkSchedules();
  }
  if (now - lastCmdForwardMs >= CMD_FORWARD_MS) {
    lastCmdForwardMs = now;
    sendCommand();
  }
  if (now - lastRssiPollMs >= RSSI_POLL_MS) {
    lastRssiPollMs = now;
    pollXbeeRssi();
  }
}

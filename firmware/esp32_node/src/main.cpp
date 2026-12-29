#include <Arduino.h>
#include <HardwareSerial.h>
#include <ArduinoJson.h>
#include <DHT.h>

#include "soc/soc.h"
#include "soc/rtc_cntl_reg.h"

#include "config.h"

HardwareSerial XBeeSerial(2);

DHT dht(PIN_DHT, DHT11);

volatile uint32_t flowPulses = 0;
volatile uint32_t lastFlowPulseUs = 0;
// Set by setPumpRelay() on every relay transition; pulses arriving before
// this deadline are the relay's own switching noise, not real flow.
volatile uint32_t flowIgnoreUntilUs = 0;
void IRAM_ATTR isrFlow() {
  uint32_t nowUs = micros();
  // Debounce: ignore edges that arrive faster than physically possible at
  // max rated flow — these are electrical noise, not real pulses.
  if (nowUs - lastFlowPulseUs < FLOW_PULSE_MIN_GAP_US) return;
  lastFlowPulseUs = nowUs;
  // Relay just switched — this edge is most likely contact-bounce/EMI from
  // that transition, not water flow. Drop it (see FLOW_RELAY_NOISE_MS).
  if ((int32_t)(nowUs - flowIgnoreUntilUs) < 0) return;
  flowPulses++;
}

bool  autoMode      = true;
float soilDryThresh = DEFAULT_SOIL_DRY;
float soilWetThresh = DEFAULT_SOIL_WET;
bool  manualPump    = false;
bool  forcePump     = false;
bool  pumpState     = false;

// Pump safety failsafe state — see MAX_PUMP_ON_MS in config.h.
unsigned long pumpOnSinceMs = 0;
bool          pumpTimedOut  = false;
bool          prevDesired   = false;

// Auto-mode burst/pause state — see AUTO_BURST_ON_MS in config.h and
// updatePump(). autoWatering is the session latch: true from the moment
// soil drops below soilDryThresh until a post-burst check finds it at/above
// soilWetThresh (or the session times out). autoPaused toggles within that
// session between "pump running this burst" and "pump off, waiting to check".
bool          autoWatering        = false;
bool          autoPaused          = false;
unsigned long autoPhaseUntilMs    = 0;
unsigned long autoWateringSinceMs = 0;

float soilPct     = 0;
float flowLpm     = 0;
float tempC       = 0.0f;
float humidityPct = 0.0f;
float tankPct     = 0.0f;

// Raw values, sent alongside the computed ones so the gateway/app can apply
// (and later re-apply) sensor calibration without reflashing this board.
int           tankRaw      = 0;
uint32_t      flowPulsesLast = 0;
unsigned long flowDtMsLast   = 0;

unsigned long lastFlowSampleMs = 0;
unsigned long lastDhtMs        = 0;
unsigned long lastTankMs       = 0;
unsigned long lastSendMs       = 0;

String xbeeRxBuf = "";

int           soilRaw          = 0;
float         soilPctLive      = 0;  // live median+EMA reading, updated every loop — used for pump control
float         soilEma          = -1; // EMA accumulator; -1 = not yet initialised
float         soilPctHeld      = 0;  // last reading taken while the pump was off & settled — used for telemetry
unsigned long soilFreezeUntilMs = 0; // soilPctHeld is frozen until millis() reaches this
unsigned long soilEmaFreezeUntilMs = 0; // soilEma updates are skipped until millis() reaches this

// =============================================================================
void setPumpRelay(bool on) {
  if (pumpState && !on) {
    // The soil ADC stays noisy for a bit even after the pump stops — keep
    // reporting the pre-pump reading until it's had time to settle.
    soilFreezeUntilMs = millis() + SOIL_SETTLE_MS;
  }

  // Relay switching injects a burst of electrical noise onto the flow
  // sensor signal line — discard any pulses just counted and ignore new
  // ones for FLOW_RELAY_NOISE_MS so this transient isn't read as flow.
  flowIgnoreUntilUs = micros() + (uint32_t)FLOW_RELAY_NOISE_MS * 1000UL;
  noInterrupts();
  flowPulses = 0;
  interrupts();

  // Same idea for the soil ADC: the ADC2 rail ramps between steady states
  // for a moment after the relay switches — skip soilEma updates until that
  // settles (see SOIL_EMA_FREEZE_MS in config.h).
  soilEmaFreezeUntilMs = millis() + SOIL_EMA_FREEZE_MS;

  // Relay module's H/L jumper is set to H (active-HIGH trigger):
  // HIGH = coil energised = COM-NO closed = pump ON.
  digitalWrite(PIN_PUMP_1, on ? HIGH : LOW);
  pumpState = on;
}

float readSoilPct() {
  // Median-of-SOIL_SAMPLE_COUNT: a handful of samples spiked by relay/pump
  // electrical noise get outvoted by the stable samples around them, so this
  // stays accurate every loop without needing to de-energise the relay first.
  int samples[SOIL_SAMPLE_COUNT];
  for (int i = 0; i < SOIL_SAMPLE_COUNT; i++) samples[i] = analogRead(PIN_SOIL_1);

  // Insertion sort — SOIL_SAMPLE_COUNT is small, so this is cheap.
  for (int i = 1; i < SOIL_SAMPLE_COUNT; i++) {
    int key = samples[i];
    int j = i - 1;
    while (j >= 0 && samples[j] > key) {
      samples[j + 1] = samples[j];
      j--;
    }
    samples[j + 1] = key;
  }
  soilRaw = samples[SOIL_SAMPLE_COUNT / 2];

  long pct = constrain(map(soilRaw, SOIL_RAW_DRY, SOIL_RAW_WET, 0, 100), 0L, 100L);

  // EMA on top of the median: damps any residual spike that still slips
  // through (e.g. sustained noise corrupting most of the 15-sample batch) so
  // the value used for pump control never jumps straight to 0%/100%. The
  // pump being on disturbs soilRaw by a variable, unpredictable amount —
  // depending on wiring it can land anywhere from "slightly past DRY" to
  // "thousands of counts above DRY" — so there's no raw-value range that
  // reliably distinguishes that disturbance from a real reading. Instead,
  // skip the update entirely whenever the pump is on, plus SOIL_EMA_FREEZE_MS
  // after it switches (letting the ADC2 rail settle), and hold soilEma at its
  // last good value the whole time. updatePump()'s burst/pause cycle only
  // ever consults soilPctLive during a pause (pump off), so it's never
  // missing a fresh reading when it matters.
  if (soilEma < 0) {
    soilEma = (float)pct;  // always initialise on the very first reading
  } else if (!pumpState && millis() >= soilEmaFreezeUntilMs) {
    soilEma += SOIL_EMA_ALPHA * ((float)pct - soilEma);
  }
  soilPctLive = soilEma;

  // Pump on, or still within the post-pump settle window -> keep reporting
  // the last good (pre-pump) value for telemetry/display. See SOIL_SETTLE_MS
  // in config.h.
  if (!pumpState && millis() >= soilFreezeUntilMs) {
    soilPctHeld = soilPctLive;
  }

  return soilPctHeld;
}

void sampleFlow() {
  unsigned long now = millis();
  unsigned long elapsedMs = now - lastFlowSampleMs;
  if (elapsedMs == 0) return;

  noInterrupts();
  uint32_t p = flowPulses; flowPulses = 0;
  interrupts();

  flowPulsesLast = p;
  flowDtMsLast   = elapsedMs;

  float minutes = elapsedMs / 60000.0f;
  flowLpm = (p / (float)FLOW_PULSES_PER_LITRE) / minutes;
  // YF-S401 cannot physically exceed its rated range — clamp residual noise.
  flowLpm = constrain(flowLpm, 0.0f, (float)FLOW_MAX_LPM);
  lastFlowSampleMs = now;

  Serial.printf("[FLOW] pulses=%u  elapsed=%lums  flowLpm=%.2f\n", p, elapsedMs, flowLpm);
}

void readTank() {
  tankRaw = analogRead(PIN_TANK_LEVEL);
  long pct = map(tankRaw, TANK_RAW_EMPTY, TANK_RAW_FULL, 0, 100);
  tankPct  = (float)constrain(pct, 0L, 100L);
}

// Priority: safety timeout > schedule override > auto (sensor) > manual
//
// Auto mode can't watch soilPctLive live while the pump runs (see
// AUTO_BURST_ON_MS in config.h), so it waters in bounded bursts: run for
// AUTO_BURST_ON_MS, pause for AUTO_BURST_PAUSE_MS to get one fresh reading,
// stop if that reading has reached soilWetThresh, otherwise start another
// burst. MAX_AUTO_WATERING_MS is a session-level give-up timer.
void updatePump() {
  unsigned long now = millis();
  bool desired;

  if (forcePump) {
    desired      = true;
    autoWatering = false;  // start fresh once the override ends
    autoPaused   = false;
  } else if (autoMode) {
    if (autoWatering) {
      if (now - autoWateringSinceMs >= MAX_AUTO_WATERING_MS) {
        // Never reached soilWetThresh within the session limit — give up.
        autoWatering = false;
        autoPaused   = false;
      } else if (autoPaused) {
        if (now >= autoPhaseUntilMs) {
          if (soilPctLive >= soilWetThresh) {
            autoWatering = false;
            autoPaused   = false;
          } else {
            autoPaused       = false;
            autoPhaseUntilMs = now + AUTO_BURST_ON_MS;
          }
        }
      } else if (now >= autoPhaseUntilMs) {
        autoPaused       = true;
        autoPhaseUntilMs = now + AUTO_BURST_PAUSE_MS;
      }
    } else if (soilPctLive < soilDryThresh) {
      autoWatering        = true;
      autoPaused          = false;
      autoWateringSinceMs = now;
      autoPhaseUntilMs    = now + AUTO_BURST_ON_MS;
    }
    desired = autoWatering && !autoPaused;
  } else {
    desired      = manualPump;
    autoWatering = false;
    autoPaused   = false;
  }

  // Safety failsafe: never let the pump run continuously past MAX_PUMP_ON_MS,
  // no matter what's driving it.
  if (desired && !prevDesired) pumpOnSinceMs = now;
  if (desired) {
    if (now - pumpOnSinceMs >= MAX_PUMP_ON_MS) pumpTimedOut = true;
  } else {
    pumpTimedOut = false;
  }
  prevDesired = desired;

  if (pumpTimedOut) {
    desired      = false;
    autoWatering = false;
    autoPaused   = false;
  }

  if (desired != pumpState) setPumpRelay(desired);
}

void sendTelemetry() {
  JsonDocument doc;
  doc["t"]       = "D";
  doc["s1"]      = soilPct;
  doc["f1"]      = flowLpm;
  doc["p1"]      = pumpState;
  doc["p1_to"]   = pumpTimedOut;
  doc["tc"]      = tempC;
  doc["h"]       = humidityPct;
  doc["tank"]    = tankPct;
  doc["tank_raw"] = tankRaw;
  doc["s1_raw"]  = soilRaw;
  doc["f1_p"]    = flowPulsesLast;
  doc["f1_dt"]   = flowDtMsLast;

  String out;
  serializeJson(doc, out);
  XBeeSerial.println(out);

  bool soilFrozen = pumpState || (millis() < soilFreezeUntilMs);

  Serial.print("[TX] ");
  Serial.println(out);
  Serial.printf("[SOIL] raw=%d (DRY=%d WET=%d) -> reported=%.1f%% live=%.1f%%%s  auto=%s\n",
                 soilRaw, SOIL_RAW_DRY, SOIL_RAW_WET, soilPct, soilPctLive,
                 soilFrozen ? " [FROZEN]" : "",
                 autoMode ? (autoWatering ? (autoPaused ? "CHECKING" : "WATERING") : "IDLE") : "off");
}

void applyCommand(JsonDocument &doc) {
  if (!doc["auto"].isNull()) autoMode      = doc["auto"].as<bool>();
  if (!doc["dry"].isNull())  soilDryThresh = doc["dry"].as<float>();
  if (!doc["wet"].isNull())  soilWetThresh = doc["wet"].as<float>();
  if (!doc["p1"].isNull())   manualPump    = doc["p1"].as<bool>();
  if (!doc["o1"].isNull())   forcePump     = doc["o1"].as<bool>();
}

void pollXBee() {
  while (XBeeSerial.available()) {
    char c = XBeeSerial.read();
    if (c == '\n') {
      xbeeRxBuf.trim();
      if (xbeeRxBuf.length() > 0) {
        JsonDocument doc;
        DeserializationError err = deserializeJson(doc, xbeeRxBuf);
        if (!err && doc["t"] == "C") {
          applyCommand(doc);
          Serial.print("[RX] ");
          Serial.println(xbeeRxBuf);
        }
      }
      xbeeRxBuf = "";
    } else if (c != '\r') {
      xbeeRxBuf += c;
      if (xbeeRxBuf.length() > 256) xbeeRxBuf = "";
    }
  }
}

// =============================================================================
void setup() {
  WRITE_PERI_REG(RTC_CNTL_BROWN_OUT_REG, 0);

  Serial.begin(115200);
  XBeeSerial.begin(XBEE_BAUD, SERIAL_8N1, PIN_XBEE_RX, PIN_XBEE_TX);
  dht.begin();

  // Explicit ADC config so soil/tank readings match the SOIL_RAW_*/TANK_RAW_*
  // calibration regardless of Arduino-core defaults. ADC2 (used by both
  // PIN_SOIL_1 and PIN_TANK_LEVEL) has no WiFi to contend with on this board
  // — see the wiring notes in config.h.
  analogReadResolution(12);        // 0-4095, matches calibration constants
  analogSetAttenuation(ADC_11db);  // full 0-3.3V input range

  pinMode(PIN_FLOW_1, INPUT_PULLUP);
  attachInterrupt(digitalPinToInterrupt(PIN_FLOW_1), isrFlow, RISING);

  pinMode(PIN_PUMP_1, OUTPUT);
  digitalWrite(PIN_PUMP_1, LOW);  // active-HIGH relay (H jumper): LOW = de-energised = pump OFF

  unsigned long now = millis();
  lastFlowSampleMs = now;
  lastDhtMs        = now - DHT_INTERVAL_MS;
  lastTankMs       = now - TANK_INTERVAL_MS;
  lastSendMs       = now;

  delay(1000);
  Serial.println("--- ESP32 Field Node — production firmware ready ---");
}

void loop() {
  pollXBee();

  unsigned long now = millis();

  soilPct = readSoilPct();

  if (now - lastDhtMs >= DHT_INTERVAL_MS) {
    lastDhtMs = now;
    float t = dht.readTemperature();
    float h = dht.readHumidity();
    if (!isnan(t)) tempC       = t;
    if (!isnan(h)) humidityPct = h;
  }

  if (now - lastTankMs >= TANK_INTERVAL_MS) {
    lastTankMs = now;
    readTank();
  }

  updatePump();

  if (now - lastSendMs >= SEND_INTERVAL_MS) {
    lastSendMs = now;
    sampleFlow();   // compute flow over the full send interval — accurate L/min
    sendTelemetry();
  }
}

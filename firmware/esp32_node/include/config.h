/*
 * config.h — ESP32 Field Node configuration
 *
 * This device has NO WiFi and NO Firebase.
 * It only communicates with the ESP8266 gateway over XBee UART.
 *
 * SINGLE-ZONE BUILD: only Zone 1's pump is functional, so only Zone 1's soil
 * moisture sensor and flow sensor are physically wired (see below). Zone 2's
 * pins (PIN_SOIL_2, PIN_FLOW_2, PIN_PUMP_2 = GPIO35 / GPIO19 / GPIO26) remain
 * defined for firmware compatibility but are left UNCONNECTED — main.cpp keeps
 * Zone 2's pump forced OFF (see updatePumps()) and simply reports whatever its
 * idle/floating pins read, which is harmless.
 *
 * ═══════════════════════════════════════════════════════════════════════════
 *  WIRING — ESP32 DevKit V1 (WROOM-32) — ZONE 1 ONLY
 * ═══════════════════════════════════════════════════════════════════════════
 *
 *  POWER RAILS
 *  ────────────────────────────────────────────────────────────────────────
 *  ESP32 3V3  → Soil Moisture Sensor VCC
 *             → DHT11 VCC
 *             → Water Level Sensor VCC   (resistive — see ⚠ note below)
 *             → XBee 3.3 V (or regulated supply)
 *  ESP32 5V   → YF-S401 Flow Sensor VCC  (Zone 1)
 *             → Relay Module VCC / JD-VCC
 *  ESP32 GND  → All sensor GNDs, Relay GND, XBee GND
 *
 *  DIGITAL / UART
 *  ────────────────────────────────────────────────────────────────────────
 *  GPIO4      → DHT11 DATA               (add 4.7 kΩ pull-up to 3.3 V)
 *  GPIO22     ← XBee DOUT                (Serial2 RX — XBee connector TX/DOUT)
 *  GPIO23     → XBee DIN                 (Serial2 TX — XBee connector RX/DIN)
 *  GPIO27     ← YF-S401 Flow Sensor SIGNAL (Zone 1 — interrupt, INPUT_PULLUP,
 *                                            left side, next to relay/GPIO25)
 *  GPIO25     → Relay IN1                (Zone 1 pump — active HIGH)
 *
 *  ANALOG (ADC2 — fine to use here since this board has no WiFi)
 *  ────────────────────────────────────────────────────────────────────────
 *  GPIO15     ← Water Level Sensor Signal (resistive tank sensor, ADC2_CH3,
 *                                           right side, next to DHT11/GPIO4)
 *  GPIO2      ← Soil Moisture Sensor AO   (Zone 1, ADC2_CH2, right side,
 *                                           next to DHT11/GPIO4)
 *  Note: GPIO2/GPIO15 are boot-strapping pins, but passive analog sensors
 *  don't drive them and have no effect on boot — safe to use as ADC inputs.
 *
 *  Caution: ADC2 channels (GPIO2/GPIO15 above) are normally unusable while
 *  the ESP32 WiFi radio is active — but this board has WiFi OFF permanently
 *  (XBee handles all networking via Serial2/UART on GPIO22/23), and the
 *  pump relay is a separate digital output (GPIO25), so there is no
 *  ADC-vs-radio or ADC-vs-relay contention here. setup() still calls
 *  analogReadResolution()/analogSetAttenuation() explicitly so the ADC
 *  scaling matches the SOIL_RAW and TANK_RAW calibration constants
 *  regardless of Arduino-core defaults.
 *
 *  RESISTIVE WATER LEVEL SENSOR ("leaf"-style, 3-pin: VCC / GND / Signal)
 *  ────────────────────────────────────────────────────────────────────────
 *  Vertical copper traces measure resistance — more submerged = higher analog
 *  output (output scales with supply voltage).
 *  ⚠ Power from ESP32 3.3 V, NOT 5 V — at 5 V its output could exceed the
 *     ESP32 ADC's 3.3 V max and damage the pin. No divider needed at 3.3 V.
 *  Sensor VCC    ← ESP32 3.3 V
 *  Sensor GND    → ESP32 GND
 *  Sensor Signal → ESP32 GPIO15 (analog input)
 *  Mount it vertically inside the tank, traces facing the water, positioned
 *  so "submerged to the top trace" corresponds to your tank's max fill level.
 *
 *  WATER FLOW SENSOR (YF-S401 — hall-effect, 3-wire)
 *  ────────────────────────────────────────────────────────────────────────
 *  Wire colours are usually:  Red = VCC | Black = GND | Yellow = Signal
 *  YF-S401 VCC    ← ESP32 5 V
 *  YF-S401 GND    → ESP32 GND
 *  YF-S401 SIGNAL → ESP32 GPIO27   (pulses counted on RISING edge in an ISR;
 *                                   internal INPUT_PULLUP enabled in code)
 *  Mount it with the flow-direction arrow printed on the body pointing the
 *  way water actually flows through the pipe — reversed flow gives no/garbage
 *  pulses. Needs 5 V to power the hall-effect element (NOT 3.3 V).
 *
 *  XBee MODULE (connected to ESP32 Serial2)
 *  ────────────────────────────────────────────────────────────────────────
 *  XBee VCC   ← ESP32 3.3 V (use XBee 3.3 V pin or regulated supply)
 *  XBee GND   ← ESP32 GND
 *  XBee DOUT  → ESP32 GPIO22 (Serial2 RX)
 *  XBee DIN   ← ESP32 GPIO23 (Serial2 TX)
 *  (All other XBee pins: NC — only power + UART needed)
 *
 * ═══════════════════════════════════════════════════════════════════════════
 *  Calibrate your soil sensor before deploying:
 *    DRY  = read raw ADC with sensor in open air
 *    WET  = read raw ADC with sensor fully submerged in water
 *  Calibrate the water level sensor the same way:
 *    EMPTY = read raw ADC with sensor completely dry
 *    FULL  = read raw ADC with sensor submerged to your tank's max fill level
 *  Then set the SOIL_RAW_ and TANK_RAW_ constants below to match your numbers.
 * ═══════════════════════════════════════════════════════════════════════════
 */
#pragma once

// ── XBee (ESP32 Hardware UART 2) ──────────────────────────────────────────────
#define PIN_XBEE_RX   22     // GPIO22 ← XBee DOUT
#define PIN_XBEE_TX   23     // GPIO23 → XBee DIN
#define XBEE_BAUD     9600   // must match XBee BD parameter (set in XCTU)

// ── Soil Moisture Sensors (capacitive, 3.3 V, analog) ────────────────────────
#define PIN_SOIL_1    2      // ADC2_CH2 — Zone 1 (right side, next to DHT11/D4)

// Calibration — 12-bit ADC (0–4095). Capacitive: lower ADC = wetter.
// Measure: DRY = probe in open air, WET = probe fully submerged in water.
// NOTE: this sensor/pin combo reads a much narrower range than the textbook
// 700-2800 (measured ~585 dry / ~375 wet on GPIO2/ADC2_CH2) — recalibrate
// these two values if you change the sensor or move it to a different pin.
#define SOIL_RAW_DRY   585
#define SOIL_RAW_WET   370

// After any relay transition, skip EMA updates for this long. The ADC2 rail
// ramps between its old and new steady state over a short window, and during
// that ramp soilRaw passes through meaningless transitional values — long
// enough at SOIL_EMA_ALPHA to drag soilEma toward 0% for an instant. This
// gives the rail time to settle before soilEma looks at it again. Combined
// with the pumpState check in readSoilPct(), soilEma only ever updates while
// the pump is off AND this window has elapsed since the last transition.
#define SOIL_EMA_FREEZE_MS  1000

// ── Flow Sensors (YF-S401, interrupt-based, 5 V hall-effect — see wiring above)
#define PIN_FLOW_1    27     // interrupt-capable, internal pull-up — Zone 1 (left side, next to relay/D25)

// Empirically calibrated for this sensor/pipe: ~50444 pulses per litre
// (datasheet value was 5880 — this unit reads much higher).
#define FLOW_PULSES_PER_LITRE  50444

// YF-S401 datasheet operating range is 0.3–6.0 L/min — anything computed
// above this is sensor noise/bounce, not real flow. Clamp to this max.
#define FLOW_MAX_LPM           6.0

// Ignore ISR triggers that fire faster than this after the previous one —
// filters electrical noise/contact-bounce on the hall-effect signal line
// without affecting real pulses. At FLOW_PULSES_PER_LITRE=50444, 6 L/min ≈
// 5044 Hz ≈ 198us period, so this must stay under that — 150us rejects
// contact-bounce/EMI up to ~6.7kHz while still passing the sensor's full
// rated range (was 50us, which only rejected noise above 20kHz and let
// slower relay-bounce trains through as if they were real flow).
#define FLOW_PULSE_MIN_GAP_US  150

// Relay switching (turning the pump on/off) injects a brief burst of
// electrical noise directly onto the flow sensor signal line — on top of
// the per-edge debounce above, discard any pulses counted in this window
// immediately after a relay transition so that burst can't inflate the
// next flow reading. Short relative to SEND_INTERVAL_MS, so it doesn't
// meaningfully affect the averaged L/min.
#define FLOW_RELAY_NOISE_MS    50

// ── DHT11 Temperature / Humidity ─────────────────────────────────────────────
#define PIN_DHT       4      // GPIO4 — DATA line (add 4.7 kΩ pull-up to 3.3 V)

// ── Pump Relays (active HIGH — board's H/L jumper set to H) ───────────────────
// HIGH energises relay = pump ON. If you move the jumper to L, swap
// HIGH<->LOW in setPumpRelay() and the boot-time digitalWrite() in setup().
#define PIN_PUMP_1    25     // GPIO25 → Relay IN1 — Zone 1 pump

// ── Resistive Water Level Sensor (analog "leaf" type, 3-pin: VCC/GND/Signal) ──
// Mount it vertically inside the tank with the copper traces facing the water:
// the more traces submerged, the lower the resistance between them and the
// HIGHER the analog output voltage (output scales with supply voltage).
// ⚠ Power it from 3.3 V, NOT 5 V — its output rises toward its supply voltage
// when submerged, and ESP32 ADC pins are only safe up to 3.3 V.
#define PIN_TANK_LEVEL     15    // GPIO15 — ADC2_CH3 (analog input, right side, next to DHT11/D4)

// Calibration — 12-bit ADC (0–4095). Resistive: more submerged = higher raw
// ADC. Measure: EMPTY = sensor completely dry, FULL = sensor submerged to your
// tank's maximum level, then set these two values to match your readings.
#define TANK_RAW_EMPTY      200
#define TANK_RAW_FULL      2800

// ── Timing ────────────────────────────────────────────────────────────────────
#define SEND_INTERVAL_MS    3000   // send telemetry packet to gateway every 3 s
#define DHT_INTERVAL_MS     3000   // DHT11 needs at least 1 s between reads
#define TANK_INTERVAL_MS    2000   // water level sensor read/smoothing interval

// ── Pump safety failsafe ──────────────────────────────────────────────────────
// Force the pump OFF if it has been continuously ON for longer than this,
// no matter what's driving it (auto mode, manual, or a schedule override).
// This guards against the pump running indefinitely if the soil reading ever
// gets stuck (e.g. electrical noise from the pump/relay disturbing the ADC
// keeps soilPct pinned below soilDryThresh). Set this comfortably higher than
// the longest "Max Duration" used by any schedule.
#define MAX_PUMP_ON_MS      (30UL * 60UL * 1000UL)  // 30 minutes

// ── Auto-mode watering bursts ──────────────────────────────────────────────────
// The soil sensor can't be trusted while the pump runs (soilRaw is disturbed
// the instant the relay energises — see SOIL_EMA_FREEZE_MS), so auto mode
// can't watch soilPctLive live during a run. Instead it waters in bounded bursts,
// then pauses briefly between them to let the ADC settle and take one fresh
// reading before deciding whether to stop or start another burst. This is
// the closest approximation to "instant" shutoff that's physically possible
// — it stops on the first post-burst check that clears soilWetThresh, rather
// than running for one long fixed duration.
#define AUTO_BURST_ON_MS     (12UL * 1000UL)  // each watering burst
#define AUTO_BURST_PAUSE_MS  (8UL * 1000UL)   // pause between bursts to let soilEma settle before checking

// Because the relay toggles every burst, MAX_PUMP_ON_MS (continuous on-time)
// never fires even if the soil never reaches soilWetThresh. This caps the
// total auto-watering SESSION instead — give up after this long no matter
// how many bursts it's taken.
#define MAX_AUTO_WATERING_MS (30UL * 60UL * 1000UL)  // 30 minutes

// ── Soil reading noise rejection ──────────────────────────────────────────────
// Electrical noise from the pump/relay can spike individual ADC samples while
// the pump runs. Rather than pausing the relay to let the reading settle
// (which stalls both the soil % and the pump for several seconds), take a
// larger batch of samples every loop and use their MEDIAN — a few spikes get
// outvoted by the stable samples around them, so soilPct stays live and
// accurate even while pump 1 is energised.
#define SOIL_SAMPLE_COUNT  15  // odd count -> single middle value as median

// On top of the median, run an Exponential Moving Average over successive
// loop iterations so any spike that still slips through a single median
// batch (e.g. sustained relay noise corrupting most of the 15 samples) gets
// damped rather than yanking the live reading straight to 0%/100%. Lower =
// smoother but slower to react; this value still settles in well under a
// second at the loop's normal (sub-10ms) iteration time.
#define SOIL_EMA_ALPHA  0.2f

// If pump/relay noise is SUSTAINED (not just a few spiky samples), the entire
// median-of-15 batch can be corrupted for as long as the pump runs — and for
// a bit longer while the ADC settles afterwards. Rather than guessing "noise"
// from the raw value (a reading beyond SOIL_RAW_DRY/WET is a perfectly normal
// real reading for very dry/wet soil, not a fault), freeze the REPORTED
// soilPct at its last good value whenever the pump relay is ON, and for
// SOIL_SETTLE_MS after it turns back OFF. This is keyed on the relay state
// (known exactly via setPumpRelay()), so it never mistakes a genuine extreme
// reading for noise.
#define SOIL_SETTLE_MS  (15UL * 1000UL)  // hold soilPct this long after pump-off

// ── Default thresholds (used until gateway sends updated values) ──────────────
#define DEFAULT_SOIL_DRY   30.0   // % — turn pump ON  below this
#define DEFAULT_SOIL_WET   70.0   // % — turn pump OFF above this

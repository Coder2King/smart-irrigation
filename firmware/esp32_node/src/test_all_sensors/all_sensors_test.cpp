#include <Arduino.h>
#include <DHT.h>
#include "config.h"

// Standalone bench test for every Zone-1 sensor + the pump relay.
// Prints a snapshot every 2s; type 'p' + Enter in the Serial Monitor to
// toggle the pump relay on/off so you can confirm the relay/pump wiring.

DHT dht(PIN_DHT, DHT22);

volatile uint32_t flowPulses = 0;
void IRAM_ATTR isrFlow() { flowPulses++; }

unsigned long lastFlowSampleMs = 0;
unsigned long lastDhtMs        = 0;
unsigned long lastPrintMs      = 0;

float tempC      = NAN;
float humidity   = NAN;
float flowLpm    = 0.0f;
bool  pumpOn     = false;   // matches the LOW (OFF) state forced on the relay pin in setup()

float readPct(int pin, int rawLow, int rawHigh) {
    int  raw = analogRead(pin);
    long pct = map(raw, rawLow, rawHigh, 0, 100);
    return (float)constrain(pct, 0L, 100L);
}

void setup() {
    Serial.begin(115200);
    delay(1000);
    Serial.println("=== All-sensor bench test (single-zone build) ===");
    Serial.println("Type 'p' + Enter to toggle the pump relay (GPIO" + String(PIN_PUMP_1) + ").");
    Serial.println("Make sure the pump can run dry briefly or is sitting in water before testing it.");

    dht.begin();

    pinMode(PIN_FLOW_1, INPUT_PULLUP);
    attachInterrupt(digitalPinToInterrupt(PIN_FLOW_1), isrFlow, RISING);

    pinMode(PIN_PUMP_1, OUTPUT);
    digitalWrite(PIN_PUMP_1, LOW);   // active HIGH relay (H jumper) — start OFF

    unsigned long now = millis();
    lastFlowSampleMs = now;
    lastDhtMs        = now - DHT_INTERVAL_MS;   // force an immediate first read
}

void loop() {
    unsigned long now = millis();

    // --- manual pump toggle over Serial ---
    if (Serial.available()) {
        char c = Serial.read();
        if (c == 'p' || c == 'P') {
            pumpOn = !pumpOn;
            digitalWrite(PIN_PUMP_1, pumpOn ? HIGH : LOW);
            Serial.print(">> Pump relay ");
            Serial.println(pumpOn ? "ON" : "OFF");
        }
    }

    // --- DHT22 (rate-limited — needs >= 2s between reads) ---
    if (now - lastDhtMs >= DHT_INTERVAL_MS) {
        lastDhtMs = now;
        bool  ok = dht.read();              // true = sensor responded with a valid checksum
        float t  = dht.readTemperature();
        float h  = dht.readHumidity();
        if (!isnan(t)) tempC = t;
        if (!isnan(h)) humidity = h;
        Serial.print("[DHT] read() -> ");
        Serial.println(ok ? "OK (sensor responded)" : "FAILED (no/garbled response — check wiring/pull-up/pin)");
    }

    // --- Flow sensor: sample pulse count once per second ---
    if (now - lastFlowSampleMs >= 1000) {
        noInterrupts();
        uint32_t pulses = flowPulses;
        flowPulses = 0;
        interrupts();
        float minutes = (now - lastFlowSampleMs) / 60000.0f;
        flowLpm = (pulses / (float)FLOW_PULSES_PER_LITRE) / minutes;
        lastFlowSampleMs = now;
    }

    // --- Print a full snapshot every 2s ---
    if (now - lastPrintMs >= 2000) {
        lastPrintMs = now;
        int soilRaw = analogRead(PIN_SOIL_1);
        int tankRaw = analogRead(PIN_TANK_LEVEL);

        Serial.println("------------------------------------------------");
        Serial.print("Soil moisture : raw=");
        Serial.print(soilRaw);
        Serial.print("   -> ");
        Serial.print(readPct(PIN_SOIL_1, SOIL_RAW_DRY, SOIL_RAW_WET));
        Serial.println(" %");

        Serial.print("Water level   : raw=");
        Serial.print(tankRaw);
        Serial.print("   -> ");
        Serial.print(readPct(PIN_TANK_LEVEL, TANK_RAW_EMPTY, TANK_RAW_FULL));
        Serial.println(" %");

        Serial.print("DHT22         : ");
        Serial.print(tempC);
        Serial.print(" *C   ");
        Serial.print(humidity);
        Serial.println(" % RH");

        Serial.print("Flow sensor   : ");
        Serial.print(flowLpm, 3);
        Serial.println(" L/min");

        Serial.print("Pump relay    : ");
        Serial.println(pumpOn ? "ON" : "OFF");
    }
}

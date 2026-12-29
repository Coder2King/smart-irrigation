# Wiring Guide — Smart Irrigation System

## System Architecture

```
┌──────────────────────────────────────┐       ┌──────────────────────────────┐
│         ESP32  (Field Node)          │ XBee  │    ESP8266  (Gateway)        │
│                                      │◄─────►│                              │
│  Soil sensor 1 & 2  (Zone 1 & 2)    │  RF   │  WiFi ──────► Firebase RTDB  │
│  Flow sensor 1 & 2                   │       │                ▲             │
│  DHT22  temp / humidity              │       │                │             │
│  Pump relay 1 & 2                    │       │            Flutter App       │
│                                      │       │                              │
│  NO WiFi — talks only via XBee       │       │  NO sensors — relay only     │
└──────────────────────────────────────┘       └──────────────────────────────┘
```

Data flow:
1. ESP32 reads sensors every 5 s → sends JSON via XBee
2. ESP8266 receives JSON → uploads to Firebase
3. Flutter app writes commands to Firebase
4. ESP8266 polls Firebase every 2 s → forwards commands to ESP32 via XBee
5. ESP32 applies commands (auto-irrigation thresholds or manual pump control)

---

## ESP32 Field Node — All Pins

### Capacitive Soil Moisture Sensors
```
Sensor 1          ESP32
VCC  ──────────── 3.3V
GND  ──────────── GND
AOUT ──────────── GPIO34  (ADC1_CH6 — input-only pin)

Sensor 2          ESP32
VCC  ──────────── 3.3V
GND  ──────────── GND
AOUT ──────────── GPIO35  (ADC1_CH7 — input-only pin)
```

### YF-S201 Flow Sensors
> Signal wire is 5V — use a 10kΩ + 10kΩ voltage divider to drop to ~2.5V.
```
Flow Sensor 1     Voltage Divider      ESP32
VCC (Red)  ─────  5V
GND (Black) ────  GND
Signal (Yel) ─┬── 10kΩ ────────────── GPIO18  (interrupt)
               └── 10kΩ ────────────── GND

Flow Sensor 2
Signal (Yel) ─┬── 10kΩ ────────────── GPIO19  (interrupt)
               └── 10kΩ ────────────── GND
```

### DHT22 Temperature / Humidity
```
DHT22             ESP32
VCC  ──────────── 3.3V
GND  ──────────── GND
DATA ──────────── GPIO4   (+ 4.7kΩ pull-up between DATA and 3.3V)
```

### Pump Relays (Zone 1 and Zone 2)
> Active HIGH: HIGH on IN pin energises the relay → pump runs.
> If your relay board is active LOW, swap HIGH↔LOW in setPump() in the firmware.
```
Relay Module      ESP32 / External Power
VCC  ──────────── 5V  (from power supply or VIN)
GND  ──────────── GND
IN1  ──────────── GPIO25   (Zone 1 pump)
IN2  ──────────── GPIO26   (Zone 2 pump)

Relay COM1 ─────  12V+ power supply
Relay NO1  ─────  Pump 1 (+)
Relay COM2 ─────  12V+ power supply
Relay NO2  ─────  Pump 2 (+)
Pump (−)   ─────  12V GND  (both pumps share the same 12V GND)
```

### XBee (to ESP8266 gateway)
> XBee logic is 3.3V — directly compatible with ESP32.
```
XBee              ESP32
VCC  ──────────── 3.3V
GND  ──────────── GND
DOUT ──────────── GPIO16  (UART2 RX)
DIN  ──────────── GPIO17  (UART2 TX)
```

---

## ESP8266 Gateway — All Pins

### XBee (to ESP32 field node)
```
XBee              NodeMCU
VCC  ──────────── 3.3V
GND  ──────────── GND
DOUT ──────────── D5  (GPIO14)  ← SoftwareSerial RX
DIN  ──────────── D6  (GPIO12)  → SoftwareSerial TX
```

> That's it — no sensors on the ESP8266. It is a pure WiFi ↔ XBee bridge.

---

## XBee Module Configuration (use XCTU software)

Both modules must be configured with matching settings before first use.

| Parameter | Value  | Notes |
|-----------|--------|-------|
| BD  | 3 (9600 baud) | Must match `XBEE_BAUD` in both config.h files |
| ID  | 1234          | PAN ID — any value; **both modules must match** |
| DL  | FFFF          | Destination address broadcast (simplest for 2-node setup) |
| AP  | 0             | Transparent (AT) mode |

**Steps in XCTU:**
1. Plug each XBee module into a USB adapter
2. Open XCTU → Add a radio module
3. Open Configuration tab
4. Set the four parameters above
5. Click **Write** on each module separately

---

## Soil Sensor Calibration

**ESP32 ADC:** 12-bit, 0–4095, 0–3.3V.  
Capacitive sensors output **lower** voltage when wetter (opposite of resistive type).

Calibration procedure:
1. Temporarily add `Serial.println(analogRead(PIN_SOIL_1));` in `setup()`
2. Flash firmware, open Serial Monitor at 115200 baud
3. **Dry:** hold probe in open air → note reading → set `SOIL_RAW_DRY`
4. **Wet:** submerge probe in water → note reading → set `SOIL_RAW_WET`
5. Remove the debug line, reflash

Typical values for ESP32 with capacitive v1.2 sensors:
| Condition | Raw ADC value |
|-----------|---------------|
| Dry air   | ~2800         |
| In water  | ~700          |

---

## Firebase Security Rules

Paste into **Firebase Console → Realtime Database → Rules:**

```json
{
  "rules": {
    "device_pairing": {
      "$code": {
        ".read":  true,
        ".write": true
      }
    },
    "users": {
      "$uid": {
        ".read":  "auth != null",
        ".write": "auth != null"
      }
    }
  }
}
```

The `device_pairing` node is public so the ESP8266 can read the pairing code
without having a UID yet. Tighten these rules after development if needed.

---

## First-Boot Checklist

- [ ] Configure both XBee modules in XCTU (same PAN ID, 9600 baud, AT mode)
- [ ] Fill in `esp8266_gateway/include/config.h` (WiFi + 3 Firebase values)
- [ ] Calibrate soil sensors, update `esp32_node/include/config.h`
- [ ] Build & flash `esp32_node` project to the ESP32
- [ ] Build & flash `esp8266_gateway` project to the NodeMCU/D1 Mini
- [ ] Open Serial Monitor on the ESP8266 (115200 baud)
- [ ] Open the app → Settings → Link New Device → note the 6-digit code
- [ ] Type the code in Serial Monitor → press Enter
- [ ] App shows "Device linked!" → dashboard receives live data

> **Note:** the old `esp32_gateway/` and `esp8266_node/` folders in this repo
> are superseded by `esp32_node/` and `esp8266_gateway/`. You can delete them.

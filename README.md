# Aquora: smart irrigation and water management

My final year project at Universiti Teknologi Malaysia, 2026. It monitors soil, air and tank level, controls a pump over a radio link, and shows live data, schedules and water cost in an app.

![Aquora dashboard](images/dashboard.jpg)

## How it works

1. **Field node (ESP32):** reads the sensors and switches the pump. It has no Wi-Fi connection.
2. **XBee Pro S1 radio link:** carries sensor data one way and pump commands the other. Tested line-of-sight range was about 160 to 180 m.
3. **Gateway (ESP8266):** passes data between the radio and Firebase over Wi-Fi.
4. **Aquora app (Flutter):** live gauges, history, schedules, manual pump control, rain-aware watering (Open-Meteo) and water billing.

| Field node | Gateway |
| --- | --- |
| ![Field node](images/field-node.jpg) | ![Gateway](images/gateway.jpg) |

## Folders

| Folder | Contents |
| --- | --- |
| `firmware/esp32_node` | Field node firmware (PlatformIO). `include/config.h` holds the current pin list |
| `firmware/esp8266_gateway` | Gateway firmware (PlatformIO) |
| `firmware/database.rules.json` | Rules that limit each user to their own data |
| `lib` | The Flutter app |
| `functions` | Cloud function for alerts |
| `evaluation` | Test scripts and result charts. The raw recordings are not included |

The hardware was built with one watering zone. The firmware keeps the pins for a second zone, but its pump is always off. `firmware/WIRING.md` describes the earlier two-zone plan, so use `config.h` for the final wiring.

## Set up your own copy

Passwords and Firebase settings are not in this repository.

1. Copy `firmware/esp8266_gateway/include/config.example.h` to `config.h` in the same folder and fill in your values.
2. Create a Firebase project, then run `flutterfire configure` to create `lib/firebase_options.dart`.
3. Build each firmware folder with PlatformIO, and the app with `flutter run`.
4. In `functions/index.js`, set `DB_INSTANCE` to your database name.

#include <Arduino.h>
#include <DHT.h>
#include "config.h"

DHT dht(PIN_DHT, DHT11);

void setup() {
    Serial.begin(115200);
    delay(1000);
    Serial.print("DHT22 test — reading on GPIO");
    Serial.println(PIN_DHT);
    dht.begin();
}

void loop() {
    delay(2500);   // DHT11 needs >= 1s between reads; 2.5s is a safe margin

    float h = dht.readHumidity();
    float t = dht.readTemperature();

    if (isnan(h) || isnan(t)) {
        Serial.println("Read failed — check wiring (DATA pin + pull-up resistor)");
        return;
    }

    Serial.print("Humidity: ");
    Serial.print(h);
    Serial.print(" %   Temperature: ");
    Serial.print(t);
    Serial.println(" *C");
}

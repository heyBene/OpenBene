// OpenBot ESP32 Base Board V1C, CN8 ToF bench diagnostic.
// This replaces the robot application temporarily; no driving or servo commands.
#include <Arduino.h>
#include <Wire.h>
#include <vl53l8cx.h>

constexpr int SDA_PIN = 15; // CN8-4
constexpr int SCL_PIN = 2;  // CN8-5 (strap pin; disconnect ToF for download if needed)
constexpr uint8_t ADDRESS = 0x29; // 7-bit; ST driver uses its own 8-bit address.
const int motorPins[] = {16,17,19,18,26,25,33,32};
VL53L8CX tof(&Wire, -1); // LPn must already be held high by the MODULE.
VL53L8CX_ResultsData results;
bool running = false;
uint32_t lastFrame = 0, frames = 0, lastReport = 0;

bool stage(const char *name, uint8_t code) {
  Serial.printf("STAGE,%s,%u\n", name, code);
  return code == 0;
}

void setup() {
  for (int pin : motorPins) {
    digitalWrite(pin, LOW);
    pinMode(pin, OUTPUT);
  }
  // Lamp transistors off. GPIO0 and the servo UART stay untouched.
  for (int pin : {4,13,22,27}) {
    digitalWrite(pin, LOW);
    pinMode(pin, OUTPUT);
  }
  Serial.begin(115200);
  delay(1500);
  Serial.println("OPENBENE_TOF_DIAGNOSTIC,1.0,CN8,SDA=15,SCL=2,100kHz");
  Serial.println("Motors disabled. Robot BLE/drive/servo application is not running.");
  if (!Wire.begin(SDA_PIN, SCL_PIN, 100000)) {
    Serial.println("FAIL,I2C_BEGIN");
    return;
  }
  Wire.setTimeOut(100);
  Serial.printf("BUS_IDLE,SDA=%d,SCL=%d\n", digitalRead(SDA_PIN), digitalRead(SCL_PIN));
  if (!digitalRead(SDA_PIN) || !digitalRead(SCL_PIN)) {
    Serial.println("FAIL,BUS_HELD_LOW,check power/pullups/wiring/module-mode");
    return;
  }
  Wire.beginTransmission(ADDRESS);
  uint8_t ack = Wire.endTransmission();
  Serial.printf("PROBE,0x29,%u\n", ack);
  if (ack) {
    Serial.println("FAIL,NO_ACK,check VIN/GND/SDA/SCL and module LPn/I2C defaults");
    return;
  }
  if (!stage("begin", tof.begin())) return;
  uint8_t alive = 0;
  if (!stage("is_alive", tof.is_alive(&alive)) || !alive) {
    Serial.printf("FAIL,IDENTITY,alive=%u\n", alive);
    return;
  }
  Serial.println("Loading sensor firmware; allow tens of seconds at 100kHz.");
  if (!stage("init", tof.init())) return;
  if (!stage("8x8", tof.set_resolution(VL53L8CX_RESOLUTION_8X8))) return;
  if (!stage("5Hz", tof.set_ranging_frequency_hz(5))) return;
  if (!stage("start", tof.start_ranging())) return;
  running = true;
  lastFrame = millis();
  Serial.println("RANGING,8x8,5Hz,units=mm,rows=sensor-native-order");
}

void loop() {
  if (!running) {
    if (millis() - lastReport > 5000) {
      lastReport = millis();
      Serial.println("HALTED,see preceding diagnostic; power off before rewiring");
    }
    delay(20);
    return;
  }
  uint8_t ready = 0;
  uint8_t status = tof.check_data_ready(&ready);
  if (status) {
    Serial.printf("FAIL,check_data_ready,%u\n", status);
    running = false;
    return;
  }
  if (ready) {
    if (!stage("read", tof.get_ranging_data(&results))) {
      running = false;
      return;
    }
    ++frames;
    lastFrame = millis();
    Serial.printf("FRAME,%lu,%lu\n", (unsigned long)frames, (unsigned long)lastFrame);
    unsigned valid = 0;
    for (unsigned row = 0; row < 8; ++row) {
      Serial.printf("MM,%u", row);
      for (unsigned col = 0; col < 8; ++col) {
        unsigned zone = row*8 + col;
        unsigned target = zone*VL53L8CX_NB_TARGET_PER_ZONE;
        bool good = results.nb_target_detected[zone] && results.target_status[target] == 5;
        if (good) ++valid;
        Serial.printf(",%d", good ? results.distance_mm[target] : -1);
      }
      Serial.println();
    }
    Serial.print("STATUS");
    for (unsigned zone = 0; zone < 64; ++zone)
      Serial.printf(",%u", results.target_status[zone*VL53L8CX_NB_TARGET_PER_ZONE]);
    Serial.printf("\nVALID,%u,64\n", valid);
  }
  if (millis() - lastFrame > 10000) {
    Serial.println("FAIL,NO_FRAME_FOR_10_SECONDS");
    tof.stop_ranging();
    running = false;
  }
  delay(5);
}

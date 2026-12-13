// BLE ride timer for LilyGO AMOLED. GPS is handled by the phone.
// Target: LilyGO T-Display-S3 AMOLED 1.91, ESP32 core 3.3.11.
// TFT_eSPI sprite used only as a framebuffer; LilyGO drives the panel.
#include <Arduino.h>
#include <LilyGo_AMOLED.h>
#include <TFT_eSPI.h>
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>
#include <atomic>
#include <freertos/FreeRTOS.h>
#include <freertos/queue.h>
#include <cstring>

static void setPayload(BLECharacteristic *ch, const char *payload, bool notifyClient);

LilyGo_Class amoled;
TFT_eSPI tft;
TFT_eSprite spr(&tft);
static bool displayOK = false;
static uint32_t started = 0, elapsed = 0;
static bool completed = false;
static bool initDisplay() {
  if (!amoled.begin()) return false;
  amoled.setRotation(0);
  if (amoled.width() < amoled.height()) amoled.setRotation(1);
  if (amoled.width() != 536 || amoled.height() != 240) return false;
  amoled.setBrightness(160);
  spr.setColorDepth(16);
  if (!spr.createSprite(amoled.width(), amoled.height())) return false;
  spr.setSwapBytes(true);
  return true;
}
static const char *SERVICE_UUID = "5b8d0001-72a6-4a9a-9b25-5c9e4f3d6a10";
static const char *STATUS_UUID  = "5b8d0002-72a6-4a9a-9b25-5c9e4f3d6a10";
static const char *TELEM_UUID   = "5b8d0003-72a6-4a9a-9b25-5c9e4f3d6a10";
static const char *CONTROL_UUID = "5b8d0004-72a6-4a9a-9b25-5c9e4f3d6a10";
static BLEServer *server = nullptr;
static BLECharacteristic *statusChar = nullptr, *telemChar = nullptr;
static std::atomic<bool> connected{false};
static std::atomic<bool> restartAdvertising{false};
static QueueHandle_t commands = nullptr;
enum Command : uint8_t { START_RIDE, STOP_RIDE };
static bool recording = false;

static uint32_t lastPublish = 0;
static bool mtuWarning = false;
static bool previousConnected = false;

class ConnectionCallbacks : public BLEServerCallbacks {
  void onConnect(BLEServer *) override {
    restartAdvertising.store(false);
    connected.store(true);
  }
  void onDisconnect(BLEServer *) override {
    connected.store(false);
    restartAdvertising.store(true);
  }
};
class ControlCallbacks : public BLECharacteristicCallbacks {
  void onWrite(BLECharacteristic *ch) override {
    String value = ch->getValue(); // Arduino ESP32 3.x API
    value.replace(" ", "");
    value.replace("\r", "");
    value.replace("\n", "");
    value.replace("\t", "");
    Command command;
    if (value == "{\"cmd\":\"start_ride\"}") command = START_RIDE;
    else if (value == "{\"cmd\":\"stop_ride\"}") command = STOP_RIDE;
    else {
      Serial.println("Unknown control command");
      return;
    }
    // Do not touch LVGL or ride state from the BLE task.
    if (xQueueSend(commands, &command, 0) != pdPASS)
      Serial.println("Control queue full");
  }
};

static void setPayload(BLECharacteristic *ch, const char *payload,
                       bool notifyClient) {
  ch->setValue(String(payload));
  if (!notifyClient || !connected.load()) return;
  // A full JSON document must fit into a single ATT notification.
  uint16_t mtu = server->getPeerMTU(server->getConnId());
  if (mtu >= 3 && strlen(payload) <= (size_t)(mtu - 3)) {
    ch->notify();
  } else if (!mtuWarning) {
    Serial.printf("BLE MTU %u too small; use client MTU >= 185.\n", (unsigned)mtu);
    mtuWarning = true;
  }
}
static void publishStatus(bool notifyClient) {
  char payload[200];
  snprintf(payload, sizeof(payload),
    "{\"battery\":-1,\"gps_locked\":false,\"satellites\":0,"
    "\"storage_free_mb\":0,\"firmware\":\"0.3.1\",\"recording\":%s}",
    recording ? "true" : "false");
  setPayload(statusChar, payload, notifyClient);
}
static void publishTelemetry(bool notifyClient) {
  char payload[100];
  snprintf(payload, sizeof(payload),
    "{\"speed_mph\":0,\"distance_mi\":0}");
  setPayload(telemChar, payload, notifyClient);
}
static bool initBLE() {
  commands = xQueueCreate(8, sizeof(Command));
  if (!commands) { Serial.println("ERROR: control queue"); return false; }
  BLEDevice::init("OpenRoute");
  BLEDevice::setMTU(247); // Local limit; the client negotiates actual MTU.
  server = BLEDevice::createServer();
  server->setCallbacks(new ConnectionCallbacks());
  BLEService *service = server->createService(SERVICE_UUID);
  statusChar = service->createCharacteristic(STATUS_UUID,
      BLECharacteristic::PROPERTY_READ | BLECharacteristic::PROPERTY_NOTIFY);
  telemChar = service->createCharacteristic(TELEM_UUID,
      BLECharacteristic::PROPERTY_NOTIFY);
  BLECharacteristic *control = service->createCharacteristic(CONTROL_UUID,
      BLECharacteristic::PROPERTY_WRITE | BLECharacteristic::PROPERTY_WRITE_NR);
#if defined(CONFIG_BLUEDROID_ENABLED)
  statusChar->addDescriptor(new BLE2902());
  telemChar->addDescriptor(new BLE2902());
#endif
  control->setCallbacks(new ControlCallbacks());
  publishStatus(false);
  publishTelemetry(false);
  service->start();
  BLEAdvertising *adv = BLEDevice::getAdvertising();
  // Split service UUID and name across advertising and scan response.
  BLEAdvertisementData advertisingData, scanResponse;
  advertisingData.setFlags(0x06);
  advertisingData.setCompleteServices(BLEUUID(SERVICE_UUID));
  scanResponse.setName("OpenRoute");
  adv->setAdvertisementData(advertisingData);
  adv->setScanResponseData(scanResponse);
  adv->setScanResponse(true);
  BLEDevice::startAdvertising();
  Serial.println("BLE advertising: OpenRoute (timer only)");
  return true;
}

static void refreshScreen() {
  if (!displayOK) return;
  char timer[24];
  unsigned long s = elapsed / 1000UL;
  snprintf(timer,sizeof(timer),"%02lu:%02lu:%02lu",s/3600,(s/60)%60,s%60);
  spr.fillSprite(TFT_BLACK);
  spr.setTextFont(1);
  spr.setTextColor(TFT_WHITE,TFT_BLACK);
  spr.setTextSize(3); spr.setCursor(18,14); spr.print("OPENROUTE");
  spr.setTextSize(2); spr.setTextColor(connected.load()?TFT_GREEN:TFT_YELLOW,TFT_BLACK);
  spr.setCursor(350,20); spr.print(connected.load()?"CONNECTED":"WAITING BLE");
  spr.drawFastHLine(16,48,504,TFT_DARKGREY);
  spr.setTextColor(TFT_LIGHTGREY,TFT_BLACK); spr.setTextSize(2);
  spr.setCursor(164,64); spr.print("ELAPSED RIDE TIME");
  spr.setTextColor(TFT_WHITE,TFT_BLACK); spr.setTextSize(8);
  spr.setCursor(76,94); spr.print(timer);
  spr.setTextSize(3); spr.setTextColor(TFT_CYAN,TFT_BLACK);
  spr.setCursor(16,165); spr.print("New Brunswick, New Jersey");
  spr.setTextSize(2); spr.setTextColor(TFT_LIGHTGREY,TFT_BLACK);
  spr.setCursor(160,196); spr.print("PRESET LOCATION");
  spr.setTextColor(recording?TFT_RED:TFT_GREEN,TFT_BLACK);
  spr.setCursor(18,220); spr.print(recording?"RIDE ACTIVE":(completed?"RIDE COMPLETE":"READY"));
  amoled.pushColors(0,0,amoled.width(),amoled.height(),(uint16_t*)spr.getPointer());
}
void setup() {
  Serial.begin(115200); delay(300);
  displayOK=initDisplay();
  Serial.println(displayOK?"AMOLED ready":"AMOLED init failed; BLE still available");
  if (!initBLE()) { Serial.println("BLE initialization failed"); return; }
  refreshScreen();
  Serial.println("OpenRoute timer ready. Serial START/STOP also supported.");
}
void loop() {
  if (!server) { delay(100); return; }
  uint32_t now=millis();
  bool changed=false;
  if (restartAdvertising.exchange(false) && !connected.load()) server->startAdvertising();
  bool linked=connected.load();
  if (linked!=previousConnected) { previousConnected=linked; mtuWarning=false; changed=true; Serial.println(linked?"BLE connected":"BLE disconnected"); }
  // USB diagnostic controls (newline terminated), nonblocking.
  static String serialLine;
  while (Serial.available()) {
    char c=Serial.read();
    if (c=='\n') {
      serialLine.trim(); serialLine.toUpperCase();
      if (serialLine=="START" || serialLine=="STOP") {
        Command cmd=serialLine=="START"?START_RIDE:STOP_RIDE;
        xQueueSend(commands,&cmd,0);
      }
      serialLine="";
    } else if (serialLine.length()<32) serialLine+=c;
  }
  Command command;
  while (xQueueReceive(commands,&command,0)==pdPASS) {
    now=millis();
    if (command==START_RIDE && !recording) {
      started=now; elapsed=0; completed=false; recording=true; changed=true; Serial.println("Ride started");
    } else if (command==STOP_RIDE && recording) {
      elapsed=now-started; recording=false; completed=true; changed=true;
      Serial.printf("Ride stopped; elapsed_ms=%lu\n",(unsigned long)elapsed);
    }
  }
  if (recording) elapsed=now-started;
  if (changed || now-lastPublish>=1000) {
    lastPublish=now; refreshScreen(); publishStatus(linked); publishTelemetry(linked);
    Serial.printf("elapsed_ms=%lu recording=%d BLE=%d GPS=unavailable\n",(unsigned long)elapsed,recording,linked);
  }
  delay(10);
}

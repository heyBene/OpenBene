#include <BLEDevice.h>
#include <BLE2902.h>
static BLECharacteristic *out;
static BLE2902 *subscription;
static volatile bool linked=false;
static volatile uint32_t token=0, received=0;
static portMUX_TYPE mux=portMUX_INITIALIZER_UNLOCKED;
class LinkEvents:public BLEServerCallbacks {
 void onConnect(BLEServer*) override {linked=true; Serial.println("BLE,UP");}
 void onDisconnect(BLEServer*) override {
   linked=false; subscription->setNotifications(false);
   BLEDevice::startAdvertising(); Serial.println("BLE,DOWN");
 }
};
class ClockWrite:public BLECharacteristicCallbacks {
 void onWrite(BLECharacteristic *c) override {
   auto v=c->getValue(); if(v.size()!=4)return;
   portENTER_CRITICAL(&mux);
   received=millis(); memcpy((void*)&token,v.data(),4);
   portEXIT_CRITICAL(&mux);
 }
};
void startRadio(){
 BLEDevice::init("BeneToF");
 auto s=BLEDevice::createServer(); s->setCallbacks(new LinkEvents());
 auto service=s->createService("77420001-18f2-4af2-a21f-2fbda4200052");
 out=service->createCharacteristic("77420002-18f2-4af2-a21f-2fbda4200052",BLECharacteristic::PROPERTY_NOTIFY);
 subscription=new BLE2902(); out->addDescriptor(subscription);
 auto clockIn=service->createCharacteristic("77420003-18f2-4af2-a21f-2fbda4200052",BLECharacteristic::PROPERTY_WRITE);
 clockIn->setCallbacks(new ClockWrite()); service->start();
 auto adv=BLEDevice::getAdvertising(); adv->addServiceUUID(service->getUUID()); adv->setScanResponse(true); adv->start();
 Serial.println("BLE,ADVERTISING,BeneToF");
}
void replyClock(){
 if(!linked || !subscription->getNotifications())return;
 portENTER_CRITICAL(&mux);
 uint32_t t=token,r=received; token=0;
 portEXIT_CRITICAL(&mux);
 if(t){
   uint32_t msg[]={0xffffffff,t,r,millis()};
   out->setValue((uint8_t*)msg,sizeof(msg)); out->notify();
 }
}
void sendRanges(uint32_t seq,uint32_t ms,int16_t *mm){
 if(!linked || !subscription->getNotifications())return;
 uint8_t data[136]; memcpy(data,&seq,4); memcpy(data+4,&ms,4); memcpy(data+8,mm,128);
 for(int i=0;i<9 && linked;i++){
   uint8_t packet[20]={0x51,(uint8_t)i,(uint8_t)seq,(uint8_t)(seq>>8)};
   int n=i==8?8:16; memcpy(packet+4,data+i*16,n);
   out->setValue(packet,n+4); out->notify(); delay(2);
 }
}

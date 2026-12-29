"""Bench check for BeneToF. Close iPhone BLE before using this."""
import asyncio, struct, time
from bleak import BleakScanner, BleakClient

def uuid(n):
    return f'7742000{n}-18f2-4af2-a21f-2fbda4200052'

async def main():
    device=await BleakScanner.find_device_by_filter(lambda d,a: uuid(1) in a.service_uuids,timeout=12)
    if not device:
        raise RuntimeError('BeneToF not seen')
    print('found',device,flush=True)
    async with BleakClient(device,timeout=15) as client:
        q=asyncio.Queue()
        await client.start_notify(uuid(2),lambda _,b:q.put_nowait(bytes(b)))
        frames=0
        buf=bytearray()
        for token in range(1,6):
            start=time.monotonic()
            await client.write_gatt_char(uuid(3),struct.pack('<I',token),response=True)
            while time.monotonic()-start<4:
                b=await asyncio.wait_for(q.get(),4)
                if b[:4]==b'\xff'*4:
                    _,reply,rx,tx=struct.unpack('<4I',b)
                    assert token==reply
                    print('clock',reply,'device_ms',rx,'net_rtt_ms',round((time.monotonic()-start)*1000-(tx-rx),2),flush=True)
                    break
                if b[0]!=81:continue
                if b[1]==0:buf.clear()
                if len(buf)!=16*b[1] or (buf and buf[:2]!=b[2:4]):continue
                buf.extend(b[4:])
                if len(buf)==136:
                    seq,ms,*mm=struct.unpack('<II64h',buf)
                    print('frame',seq,ms,'valid',sum(x>=0 for x in mm),flush=True)
                    frames+=1
            else:raise TimeoutError()
            await asyncio.sleep(.5)
        print('complete frames',frames)
asyncio.run(main())

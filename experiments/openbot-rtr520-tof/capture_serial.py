"""Finite, read-only capture of the CN8 diagnostic UART (pip install pyserial)."""
import argparse
import json
from pathlib import Path
import time
import serial
import sys

# Boot ROM bytes may not be valid UTF-8. Preserve raw bytes in the log while
# keeping Windows console encoding from terminating the capture.
sys.stdout.reconfigure(encoding='utf-8', errors='backslashreplace')

p = argparse.ArgumentParser()
p.add_argument('--port', default='COM11')
p.add_argument('--seconds', type=float, default=30)
p.add_argument('--output', type=Path, required=True)
p.add_argument('--reset', action='store_true')
args = p.parse_args()
args.output.parent.mkdir(parents=True, exist_ok=True)
s = serial.Serial(port=None, baudrate=115200, timeout=0.3)
s.dtr = False
s.rts = False
s.port = args.port
s.open()
frames = 0
errors = []
stages = []
try:
    if args.reset:
        s.rts = True
        time.sleep(0.15)
        s.rts = False
    deadline = time.monotonic() + args.seconds
    with args.output.open('wb') as out:
        while time.monotonic() < deadline:
            data = s.readline()
            if not data:
                continue
            out.write(data)
            line = data.decode('utf-8', errors='replace').strip()
            if line.startswith('FRAME,'):
                frames += 1
            if line.startswith('FAIL,'):
                errors.append(line)
            if line.startswith('STAGE,'):
                if not line.startswith('STAGE,read,'):
                    stages.append(line)
            if not line.startswith(('MM,', 'STATUS,', 'STAGE,read,')):
                print(line, flush=True)
finally:
    s.close()
summary = {'port':args.port, 'capture_seconds':args.seconds,
           'frames_observed':frames, 'errors':errors, 'stages':stages,
           'raw_log':str(args.output.resolve())}
args.output.with_suffix('.json').write_text(json.dumps(summary, indent=2), encoding='utf-8')
print(json.dumps(summary, indent=2))

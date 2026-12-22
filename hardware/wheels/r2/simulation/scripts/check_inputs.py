"""Record correspondence between physical PCB pin maps and simulation harness."""
from pathlib import Path
import csv
import hashlib
import json

b = Path(__file__).resolve().parents[1]
rows = {r['位号']: r for r in csv.DictReader((b.parent/'bom/BOM_R2.csv').open(encoding='utf-8-sig'))}
checks = {}
for i, rail, rtop, rbottom in [(1,'P3V3','R22','R23'), (2,'M12V','R24','R25'), (3,'SERVO7','R26','R27')]:
    u = f'U{i}'
    expected = f'1=GND 2=SW{u} 3=VBAT 4=FB{u} 5=OFF_N 6=BT{u}'
    assert rows[u]['网络按脚号'] == expected
    assert rows[f'C{i+23}']['设计值'].startswith('100nF')
    assert rows[f'L{i}']['设计值'].startswith('10uH')
    top = float(rows[rtop]['设计值'].split('k')[0])*1000
    bottom = float(rows[rbottom]['设计值'].split('k')[0])*1000
    checks[u] = {'pcb_pin_map': expected, 'subckt_order': ['BOOT','EN','GND','PH','VIN','VSENSE'],
                 'net_order_in_deck': ['boot','en','0','sw','vin','fb'],
                 'nominal_at_datasheet_0_596V': .596*(1+top/bottom),
                 'nominal_at_model_0_600V': .600*(1+top/bottom)}
original = (b/'models/ti-original/TPS54302_PSPICE_TRANS/TPS54302_TRANS.LIB').read_bytes()
adapted = (b/'models/TPS54302_ngspice.LIB').read_bytes()
expected = original.replace(b'.IC         V(EN )=0',b'* ngspice portability: external EN initial condition moved into test deck')
assert adapted == expected
checks['model_compatibility_edit'] = 'Only external EN initial condition relocation, no control equations or device parameters changed'
checks['original_model_sha256'] = hashlib.sha256(original).hexdigest()
checks['adapted_model_sha256'] = hashlib.sha256(adapted).hexdigest()
(b/'results/input_mapping_check.json').write_text(json.dumps(checks, indent=2), encoding='utf8')
print(json.dumps(checks, indent=2))

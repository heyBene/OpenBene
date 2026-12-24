"""Check connector reuse against reconstructed copper and chip pad geometry."""
import json
import math
from trace_copper import Copper, ROOT, OUT, placements, coord, connector

c = Copper(ROOT/'openbot_baseboard_v1c/gerber', ['Gerber_TopLayer.GTL','Gerber_BottomLayer.GBL','Gerber_InnerLayer1.G1','Gerber_InnerLayer2.G2'])
rows = placements(ROOT/'openbot_baseboard_v1c/reference/PickAndPlace_BaseBoard_ESP32_V1C_UTF8.tsv')
u2 = rows['U2']
x1,y1 = coord(u2,'Pad X'),coord(u2,'Pad Y')
points = {i:(x1-(i-1)*1.27,y1) for i in range(1,15)}
points.update({i:(x1-(38-i)*1.27,y1-17) for i in range(25,39)})
# Third row, from the module land pattern, is not used for assigning a cable.
points.update({i:(8.50011,35.71505-(i-15)*1.27) for i in range(15,25)})
labels = {1:'GND',2:'3V3',3:'EN',4:'GPIO36',5:'GPIO39',6:'GPIO34',7:'GPIO35',8:'GPIO32',9:'GPIO33',10:'GPIO25',11:'GPIO26',12:'GPIO27',13:'GPIO14',14:'GPIO12',15:'GND',16:'GPIO13',23:'GPIO15',24:'GPIO2',25:'GPIO0',26:'GPIO4',27:'GPIO16',28:'GPIO17',29:'GPIO5',30:'GPIO18',31:'GPIO19',33:'GPIO21',34:'GPIO3',35:'GPIO1',36:'GPIO22',37:'GPIO23',38:'GND'}
pad_nets = {labels[i]:c.net(x,y,0) for i,(x,y) in points.items() if i in labels}
conns={ref:connector(c,rows[ref],n) for ref,n in {'CN1':6,'CN2':6,'CN3':6,'CN4':6,'CN5':10,'CN8':6,'CN9':3,'CN12':2}.items()}
checks=[]
def check(name,ok):
    checks.append({'check':name,'pass':bool(ok)})
    assert ok,name
check('MCU ground and 3V3 are distinct',pad_nets['GND'] != pad_nets['3V3'])
for ref,sig in [('CN1','GPIO21'),('CN2','GPIO35'),('CN3','GPIO23'),('CN4','GPIO36')]:
    check(ref+' pin4 equals '+sig,conns[ref][3]['net']==pad_nets[sig])
    check(ref+' pin5 equals ground',conns[ref][4]['net']==pad_nets['GND'])
check('CN5 pin2 equals ESP32 UART0 RX GPIO3',conns['CN5'][1]['net']==pad_nets['GPIO3'])
check('CN5 pin3 equals ESP32 UART0 TX GPIO1',conns['CN5'][2]['net']==pad_nets['GPIO1'])
check('CN9 pin1 equals 3V3',conns['CN9'][0]['net']==pad_nets['3V3'])
check('CN9 pin2 equals input-only GPIO34',conns['CN9'][1]['net']==pad_nets['GPIO34'])
driver_nets={}
for ref in ['U4','U5','U6','U7']:
    row=rows[ref];x,y=coord(row,'Mid X'),coord(row,'Mid Y');sg=1 if row['Rotation']=='270' else -1
    driver_nets[ref]={i+1:c.net(x+sg*dx,y+sg*dy,0) for i,(dx,dy) in enumerate([(-3.01,1.905),(-3.01,.635),(-3.01,-.635),(-3.01,-1.905),(3.01,-1.905),(3.01,-.635),(3.01,.635),(3.01,1.905)])}
    check(ref+' pin1 ground',driver_nets[ref][1]==pad_nets['GND'])
    check(ref+' VM pin5 equals LED CN12 pin1',driver_nets[ref][5]==conns['CN12'][0]['net'])
check('LED CN12 pin2 is not ground',conns['CN12'][1]['net']!=pad_nets['GND'])
check('LED CN12 pin2 reaches Q6 collector pad',c.net(66.80708,13.99537,0)==conns['CN12'][1]['net'])
front=json.loads((OUT/'front_original_connectivity.json').read_text())
f=front['connectors']
for i in range(3):
    check('Front CN1 CN2 CN3 pin'+str(i+1)+' shared',f['CN1'][i]['net']==f['CN2'][i]['net']==f['CN3'][i]['net'])
check('Six contacts on CN2/CN3 provide only 3 copper nets',len({tuple(pin['net']) for ref in ['CN2','CN3'] for pin in f[ref]})==3)
out={'scope':'Static geometric checks on unchanged original Gerbers, not physical measurements. Connector numbers derived from official placement and pitch; verify housing orientation before making cables.', 'checks':checks,'module_signal_net_groups':pad_nets,'base_connectors':conns,'driver_pin_net_groups':driver_nets,'front_bump_connectors':f,'passed':len(checks)}
(OUT/'port_audit.json').write_text(json.dumps(out,indent=2),encoding='utf-8')
print(json.dumps({'checks_passed':len(checks),'CN8_pin_nets':[p['net'] for p in conns['CN8']],'GPIO2':pad_nets['GPIO2'],'GPIO15':pad_nets['GPIO15'],'GPIO0':pad_nets['GPIO0']},indent=2))

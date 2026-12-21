from pathlib import Path
import json,re,uuid,math,csv
HERE=Path(__file__).resolve().parent
old=HERE.parent/'Wheels_V3_EDA_draft/build_draft.py'
exec(old.read_text(encoding='utf8').split("ctrl=sheet(")[0])
ROOT=HERE; PROJECT='Wheels_R2'
NS=uuid.UUID('01632561-8a44-4e93-a523-0085f4872793')
def ic(name,left,right):
    n=max(len(left),len(right));h=(n+1)*2.54
    ps=[]
    for side,items in [('L',left),('R',right)]:
        for i,(number,label,typ) in enumerate(items):
            ps.append(pin(number,label,-20.32 if side=='L' else 20.32,(n-1)*1.27-i*2.54,0 if side=='L' else 180,typ))
    define(name,30.48,h,ps)
P='passive'; I='input'; O='output'; PI='power_in'; PO='power_out'
ic('TPS54302',[('3','VIN',PI),('1','GND',PI),('5','EN',I)],[('2','SW',O),('4','FB',I),('6','BOOT',P)])

ic('PMOS',[('5','D',P),('6','D',P),('7','D',P),('8','D',P),('4','G',I)],[('1','S',P),('2','S',P),('3','S',P)])
ic('BUFFER',[('1','OE_N',I),('2','A',I),('3','GND',PI)],[('5','VCC',PI),('4','Y','tri_state')])
ic('NMOS',[('1','G',I),('2','S',P)],[('3','D',P)])
ic('LDO5',[('1','GND',PI),('3','VIN',PI)],[('2','VOUT',PO)])
ic('USBESD',[('1','IO1',P),('3','IO2',P),('2','GND',P)],[('6','IO1',P),('4','IO2',P),('5','VBUS',P)])
module=['GND','3V3','EN','GPIO4','GPIO5','GPIO6','GPIO7','GPIO15','GPIO16','GPIO17','GPIO18','GPIO8','GPIO19','GPIO20','GPIO3','GPIO46','GPIO9','GPIO10','GPIO11','GPIO12','GPIO13','GPIO14','GPIO21','GPIO47','GPIO48','GPIO45','GPIO0','GPIO35','GPIO36','GPIO37','GPIO38','GPIO39','GPIO40','GPIO41','GPIO42','GPIO44','GPIO43','GPIO2','GPIO1','GND','GND']
ic('WROOM_S3',[(str(i+1),v, PI if v in ('GND','3V3') else (I if v=='EN' else 'bidirectional')) for i,v in enumerate(module[:21])],[(str(i+22),v,PI if v=='GND' else 'bidirectional') for i,v in enumerate(module[21:])])
usb={'A1':'GND','A4':'VBUS','A5':'CC1','A6':'DP','A7':'DM','A8':'SBU1','A9':'VBUS','A12':'GND','B1':'GND','B4':'VBUS','B5':'CC2','B6':'DP','B7':'DM','B8':'SBU2','B9':'VBUS','B12':'GND','SH':'GND'}
ic('USBC',[(n,v,P) for n,v in list(usb.items())[:9]],[(n,v,P) for n,v in list(usb.items())[9:]])
for name in ['L','D','ZENER','FUSE','SW']:
    define(name,5.08,5.08,[pin(1,'1',0,7.62,270,length=5.08),pin(2,'2',0,-7.62,90,length=5.08)],kind='resistor',prefix=name[0],show_pin_names=False,show_pin_numbers=True)
SHEETS=[]
pages=[sheet('01_Power.kicad_sch','4S input and three integrated buck converters',2),sheet('02_Control.kicad_sch','ESP32-S3 USB and two expansion UARTs',3),sheet('03_Motors.kicad_sch','Two independent 12V motor channels',4),sheet('04_Servo.kicad_sch','Single half duplex tilt servo interface',5)]
allparts=[]
def add(pg,n,r,v,nets,fp,bx,by,rot=0):
    s=pages[pg];idx=len(s['components']);x=58+(idx%4)*96;y=39+(idx//4)*28
    if n=='WROOM_S3':x=110;y=100
    elif pg==1:
        idx-=1;x=265+(idx%2)*82;y=46+(idx//2)*31
    place(s,n,r,v,x,y,'', 'ENGINEERING DRAFT')
    c=s['components'][-1];c.update(nets={str(k):v for k,v in nets.items()},fp=fp,bx=bx,by=by,rot=rot)
    allparts.append(c);return c
RFP='Resistor_SMD:R_0805_2012Metric'; CFP='Capacitor_SMD:C_0805_2012Metric'
def r(pg,ref,v,a,b,x,y,fp=RFP):return add(pg,'R',ref,v,{1:a,2:b},fp,x,y)
def cap(pg,ref,v,a,b,x,y,bulk=False):return add(pg,'C',ref,v,{1:a,2:b},'Capacitor_SMD:CP_Elec_8x10' if bulk else CFP,x,y)
def two(pg,typ,ref,v,a,b,fp,x,y):return add(pg,typ,ref,v,{1:a,2:b},fp,x,y)
CON='Connector_PinHeader_2.54mm:PinHeader_1x0'
def con(pg,ref,v,nets,x,y,n=2):return add(pg,f'Connector_{n}P_TBD',ref,v,dict(enumerate(nets,1)),CON+str(n)+'_P2.54mm_Vertical',x,y)
con(0,'J1','4S PACK / protected',['BAT_P','GND'],6,73)
con(0,'J2','CHARGE / BMS common port',['CHG_P','GND'],20,73)
two(0,'FUSE','F1','0466005.NRHF 5A 32V','BAT_P','BATT_FUSED','Fuse:Fuse_1206_3216Metric',7,65)
two(0,'FUSE','F2','0466002.NRHF 2A','CHG_P','CHG_F','Fuse:Fuse_1206_3216Metric',20,65)
add(0,'PMOS','Q1','AO4407A / 30V',{1:'VBAT',2:'VBAT',3:'VBAT',4:'REV_G',5:'BATT_FUSED',6:'BATT_FUSED',7:'BATT_FUSED',8:'BATT_FUSED'},'Package_SO:SOIC-8_3.9x4.9mm_P1.27mm',13,58)
r(0,'R1','100k','REV_G','GND',6,56)
two(0,'ZENER','D1','12V gate clamp K=1','VBAT','REV_G','Diode_SMD:D_SOD-123',6,59)
con(0,'J3','ENABLE SWITCH closed=OFF',['GND','OFF_N'],30,73)

allparts[0]['fp']='Connector_JST:JST_VH_B2P-VH_1x02_P3.96mm_Vertical'
allparts[1]['fp']='Connector_JST:JST_XH_B2B-XH-A_1x02_P2.50mm_Vertical'
two(0,'D','D7','SS54 K=1','BAT_P','CHG_F','Diode_SMD:D_SMA',0,0)
for i,(out,rt) in enumerate(zip(['P3V3','M12V','SERVO7'],['45.3k','191k','107k'])):
    u='U'+str(i+1);sw='SW'+u;fb='FB'+u;bt='BT'+u
    add(0,'TPS54302',u,'TPS54302DDCR',{1:'GND',2:sw,3:'VBAT',4:fb,5:'OFF_N',6:bt},'Package_TO_SOT_SMD:SOT-23-6',0,0)
    two(0,'L','L'+str(i+1),'10uH XGL1060-103MEC','SW'+u,out,'Wheels:L_Coilcraft_XGL1060-103MEC',0,0)
    for n,val,a,b,sz in [(1,'10uF 35V','VBAT','GND','1210'),(2,'22uF 25V',out,'GND','1210'),(3,'100nF 50V','VBAT','GND','0603'),(24,'100nF 25V',bt,sw,'0603'),(33,'22uF 25V',out,'GND','1210')]:
        c=cap(0,'C'+str(n+(i*3 if n<4 else i)),val,a,b,0,0)
        c['fp']='Capacitor_SMD:C_'+('1210_3225Metric' if sz=='1210' else '0603_1608Metric')
    r(0,'R'+str(22+i*2),rt+' 0.1%',out,fb,0,0)
    r(0,'R'+str(23+i*2),'10k 0.1%',fb,'GND',0,0)
cap(0,'C36','100uF 35V','VBAT','GND',0,0,True)['fp']='Capacitor_SMD:CP_Elec_8x10'
two(0,'ZENER','D5','SMBJ13A regen clamp / energy VERIFY','M12V','GND','Diode_SMD:D_SMB',24,23)
two(0,'ZENER','D6','SMBJ17A input transient / VERIFY','VBAT','GND','Diode_SMD:D_SMB',17,58)
gp={4:'BAT_ADC',5:'SERVO_RX',6:'SERVO_TX',7:'SERVO_TX_EN',8:'ML_IN1',9:'ML_IN2',10:'MR_IN1',11:'MR_IN2',13:'ENC_RA',14:'ENC_RB',15:'ENC_LA',16:'ENC_LB',1:'DIY2_TX',2:'DIY2_RX',43:'UART0_TX',44:'UART0_RX',19:'USB_DM',20:'USB_DP',0:'BOOT'}
mn={}
for i,name in enumerate(module):
    net={'GND':'GND','3V3':'P3V3','EN':'EN'}.get(name)
    if name.startswith('GPIO'):net=gp.get(int(name[4:]))
    mn[i+1]=net
add(1,'WROOM_S3','U4','ESP32-S3-WROOM-1-N8R8',mn,'Wheels:ESP32-S3-WROOM-1',30,6)
r(1,'R5','10k','P3V3','EN',43,9)
cap(1,'C11','1uF 16V','EN','GND',46,9)
cap(1,'C12','10uF 10V','P3V3','GND',42,12)
cap(1,'C13','100nF 16V','P3V3','GND',46,12)
two(1,'SW','SW1','RESET','EN','GND','Button_Switch_SMD:SW_SPST_TL3305A',50,8)
two(1,'SW','SW2','BOOT','BOOT','GND','Button_Switch_SMD:SW_SPST_TL3305A',55,8)
un={n:{'GND':'GND','VBUS':'USB5','CC1':'CC1','CC2':'CC2','DP':'D_PLUS','DM':'D_MINUS'}.get(v) for n,v in usb.items()}
add(1,'USBC','J4','USB-C / BATTERY POWER REQUIRED',un,'Wheels:USB_C_Receptacle_HRO_TYPE-C-31-M-12',59,13,90)
r(1,'R6','5.1k','CC1','GND',54,17);r(1,'R7','5.1k','CC2','GND',54,20)
r(1,'R8','22R','D_PLUS','USB_DP',48,17);r(1,'R9','22R','D_MINUS','USB_DM',48,20)
add(1,'USBESD','U5','USBLC6-2SC6',{1:'D_PLUS',6:'D_PLUS',3:'D_MINUS',4:'D_MINUS',2:'GND',5:'USB5'},'Package_TO_SOT_SMD:SOT-23-6',53,13)
con(1,'J5','UART2 DIY 3V3 TTL',['GND','P3V3','DIY2_TX','DIY2_RX'],56,26,4)
con(1,'J6','UART0 DEBUG 3V3 TTL',['GND','P3V3','UART0_TX','UART0_RX'],56,34,4)
r(1,'R10','100k 1%','VBAT','BAT_ADC',46,27);r(1,'R11','20k 1%','BAT_ADC','GND',46,30)
cap(1,'C14','100nF','BAT_ADC','GND',50,29)
for idx,(u,j,x,prefix,enc) in enumerate([('U6','J7',12,'ML','ENC_L'),('U7','J8',45,'MR','ENC_R')]):
    add(2,'DRV8870_DDA',u,'DRV8870DDAR / Ilim ~1.22A',{1:'GND',2:prefix+'_IN2',3:prefix+'_IN1',4:'P3V3',5:'M12V',6:prefix+'_P',7:prefix+'_ISEN',8:prefix+'_N',9:'GND'},'Package_SO:TI_SO-PowerPAD-8',x,21)
    add(2,'Connector_6P_TBD',j,'520 12V110RPM VERIFY HARNESS',{1:prefix+'_P',2:'P3V3',3:enc+'A',4:enc+'B',5:'GND',6:prefix+'_N'},'Connector_JST:JST_PH_B6B-PH-K_1x06_P2.00mm_Vertical',x-5,3)
    r(2,'R'+str(12+idx*3),'0.27R 1% 1W',prefix+'_ISEN','GND',x,28,'Resistor_SMD:R_2512_6332Metric')
    r(2,'R'+str(13+idx*3),'4.7k pullup / DNP if pushpull',enc+'A','P3V3',x-5,15)
    r(2,'R'+str(14+idx*3),'4.7k pullup / DNP if pushpull',enc+'B','P3V3',x+4,15)
    cap(2,'C'+str(15+idx*2),'100nF 25V','M12V','GND',x+6,21)
    cap(2,'C'+str(16+idx*2),'100uF 25V','M12V','GND',x-7,22,True)
add(3,'LDO5','U8','AMS1117-5.0',{1:'GND',2:'P5V','3':'SERVO7'},'Package_TO_SOT_SMD:SOT-223-3_TabPin2',55,61)
cap(3,'C19','10uF 16V','SERVO7','GND',50,65);cap(3,'C20','10uF 16V','P5V','GND',56,65)
add(3,'BUFFER','U9','SN74AHCT1G125DBVR',{1:'TX_OE_N',2:'SERVO_TX',3:'GND',4:'TX_BUF',5:'P5V'},'Package_TO_SOT_SMD:SOT-23-5',35,62)
add(3,'BUFFER','U10','SN74LVC1G125DBVR',{1:'GND',2:'SERVO_BUS',3:'GND',4:'SERVO_RX',5:'P3V3'},'Package_TO_SOT_SMD:SOT-23-5',40,67)
add(3,'NMOS','Q2','2N7002',{1:'SERVO_TX_EN',2:'GND',3:'TX_OE_N'},'Package_TO_SOT_SMD:SOT-23',30,64)
r(3,'R18','10k','P5V','TX_OE_N',32,67)
r(3,'R19','100k','SERVO_TX_EN','GND',28,68)
r(3,'R20','100R','TX_BUF','SERVO_BUS',37,72)
r(3,'R21','4.7k','P5V','SERVO_BUS',43,71)
cap(3,'C21','100nF','P5V','GND',35,65);cap(3,'C22','100nF','P3V3','GND',43,67)
con(3,'J9','TILT SERVO VERIFY 7.0V',['GND','SERVO7','SERVO_BUS'],41,77,3)
cap(3,'C23','100uF 25V','SERVO7','GND',49,71,True)

allparts[[a['ref'] for a in allparts].index('J9')]['fp']='Connector_JST:JST_XH_B3B-XH-A_1x03_P2.50mm_Vertical'
rootid=uid('root')
define('PWRFLAG',2.54,2.54,[pin('1','PWR',0,0,0,PO,length=0)],prefix='#FLG')
def tx(x,y,msg,key,size=1.27):
    return f'(text {q(msg)} (at {x} {y} 0) {effects(size,"left top")} (uuid {q(uid(key))}))'
def head(u,title):
    return [f'(kicad_sch (version 20231120) (generator "wheels_integrated") (uuid {q(u)}) (paper "A2")',f'(title_block (title {q(title)}) (rev "R2 ROUTED REVIEW") (comment 1 "NOT FOR FABRICATION - VERIFY SERVO AND POWER COMPONENTS"))']

groups=[
 [('01    PACK INPUT   /   Common-port 4S BMS   /   J3 short = shutdown', 'J1 F1 Q1 D1 R1 D6 C36 J3 J2 F2 D7'),
  ('02    LOGIC   /   3.30 V','U1 L1 C1 C3 C24 C2 C33 R22 R23'),
  ('03    TRACTION   /   11.98 V nominal   /   dropout near end of discharge','U2 L2 C4 C6 C25 C5 C34 R24 R25 D5'),
  ('04    TILT   /   6.97 V nominal   /   confirm servo before connection','U3 L3 C7 C9 C26 C8 C35 R26 R27')],
 [('01    ESP32-S3   /   N8R8   /   3V3','U4 R5 C11 C12 C13 SW1 SW2'),('02    USB-C   /   data only   /   external power required','J4 U5 R6 R7 R8 R9'),('03    UART2 expansion   /   UART0 debug   /   battery measurement','J5 J6 R10 R11 C14')],
 [('01    LEFT   /   12 V brushed motor   /   3.3 V encoder','U6 J7 C15 C16 R12 R13 R14'),('02    RIGHT   /   12 V brushed motor   /   3.3 V encoder','U7 J8 C17 C18 R15 R16 R17')],
 [('01    TILT POWER   /   5 V logic only','U8 C19 C20 C23 J9'),('02    HALF DUPLEX   /   TX_EN high drives the bus   /   release after last stop bit','U9 U10 Q2 R18 R19 R20 R21 C21 C22')]]
def group_layout(si,a):
 seen=set()
 for idx,(label,refs) in enumerate(groups[si]):
  base=32+idx*([85,115,142,142][si])
  a.append(tx(20,base,label,f'g{si}_{idx}',2))
  for i,r in enumerate(refs.split()):
   c=next(c for c in pages[si]['components'] if c['ref']==r)
   col=i%6;row=i//6
   x=60+col*92;y=base+23+row*31
   if si==1 and idx==0:
    if i==0:x=93;y=base+50
    else:x=210+((i-1)%3)*115;y=base+31+((i-1)//3)*39
   if si==1 and idx==1:y=base+43
   if si>=2:y=base+36+row*52
   c['x']=round(x/1.27)*1.27;c['y']=round(y/1.27)*1.27;seen.add(r)
 assert seen=={c['ref'] for c in pages[si]['components']},seen^{c['ref'] for c in pages[si]['components']}

for si,s in enumerate(pages):
    a=head(s['uuid'],s['title']);used=list(dict.fromkeys(c['name'] for c in s['components']))
    if si==0:used.append('PWRFLAG')
    a.append('(lib_symbols '+'\n'.join(lib_symbol(n) for n in used)+')')
    if si==0:
        for i,net in enumerate(['GND','VBAT','P3V3','M12V','SERVO7']):
            x=round((50+i*80)/1.27)*1.27;y=round(390/1.27)*1.27;u=uid('flag'+net)
            a.append(f'(symbol (lib_id "WheelsDraft:PWRFLAG") (at {x} {y} 0) (unit 1) (in_bom no) (on_board no) (dnp no) (uuid {q(u)}) '+prop('Reference','#FLG'+str(i+1),x,y,True)+prop('Value','PWR_FLAG',x,y,True)+f'(pin "1" (uuid {q(uid("flagpin"+net))})) (instances (project {q(PROJECT)} (path {q("/"+rootid+"/"+s["root_sheet_uuid"])} (reference {q("#FLG"+str(i+1))}) (unit 1)))))')
            a.append(f'(global_label {q(net)} (shape bidirectional) (at {x} {y} 0) {effects(1.016,"left")} (uuid {q(uid("flaglabel"+net))}))')
    a.append(tx(20,15,s['title'],'title'+str(si),2.54))
    a.append(tx(20,23,'GLOBAL NET LABELS CONNECT ACROSS SHEETS / VALUES ARE DESIGN CANDIDATES','note'+str(si)))
    group_layout(si,a)
    for c in s['components']:
        d=SYMBOLS[c['name']];x=c['x'];y=c['y'];ref=c['ref'];key=ref
        z=[f'(symbol (lib_id {q("WheelsDraft:"+c["name"])}) (at {x} {y} 0) (unit 1) (in_bom yes) (on_board yes) (dnp no) (uuid {q(uid(key))})']
        passive=c['name'] in ['R','C','L','D','ZENER','FUSE','SW']
        px=x+17 if passive else x
        py=y-2.54 if passive else y-d['h']/2-5.08
        z += [prop('Reference',ref,px,py),prop('Value',c['value'],px,py+2.54,size=1.016),prop('Footprint',c['fp'],x,y,True),prop('Datasheet',d['ds'],x,y,True)]
        for pn in d['pins']:z.append(f'(pin {q(pn["number"])} (uuid {q(uid(key+pn["number"]))}))')
        path='/'+rootid+'/'+s['root_sheet_uuid']
        c['path']=path+'/'+uid(key)
        z.append(f'(instances (project {q(PROJECT)} (path {q(path)} (reference {q(ref)}) (unit 1))))')
        a.append('\n'.join(z)+')')
        for pn in d['pins']:
            xx=x+pn['x'];yy=y-pn['y'];net=c['nets'].get(pn['number'])
            if net is None:a.append(f'(no_connect (at {xx} {yy}) (uuid {q(uid("nc"+key+pn["number"]))}))');continue
            angle=180 if pn['angle']==180 else 0;ex=xx+5.08 if angle==180 else xx-5.08
            a.append(f'(wire (pts (xy {xx} {yy}) (xy {ex} {yy})) (stroke (width 0) (type default)) (uuid {q(uid("w"+key+pn["number"]))}))')
            a.append(f'(global_label {q(net)} (shape bidirectional) (at {ex} {yy} {angle}) {effects(1.016,"left")} (uuid {q(uid("n"+key+pn["number"]))}))')
    a.append(')');(ROOT/s['filename']).write_text('\n'.join(a),encoding='utf8')
a=head(rootid,'Wheels Integrated 66x88 / 2 motors + 1 tilt servo')+['(lib_symbols)']
a.append(tx(20,20,'WHEELS INTEGRATED 66 x 88 mm','main',3))
a.append(tx(20,45,'4S protected pack, max 16.8V. 2 x 520 12V110RPM, 1 tilt bus servo.\n3 integrated buck rails. Motor current limit approx 1.22A each.\nServo output candidate 7.0V MUST MATCH ACTUAL SERVO BEFORE POWER.\nUSB data only, battery power required. UART2 DIY and UART0 recovery.\nCharging common-port BMS only, 2A fuse provisional.\nParts MPN/inductor saturation/capacitor ESR/thermal review still required.','mainnote',1.524))
for i,s in enumerate(pages):
    x=320;y=45+i*65
    a.append(f'(sheet (at {x} {y}) (size 160 38) (stroke (width 0.254) (type default)) (fill (color 0 0 0 0)) (uuid {q(s["root_sheet_uuid"])}) '+prop('Sheetname',s['title'],x,y-2.54)+prop('Sheetfile',s['filename'],x,y+40.64)+f'(instances (project {q(PROJECT)} (path {q("/"+rootid)} (page {q(s["number"])})))))')
a+=['(sheet_instances (path "/" (page "1"))) ',')']
(ROOT/(PROJECT+'.kicad_sch')).write_text('\n'.join(a),encoding='utf8')
(ROOT/'parts.json').write_text(json.dumps(allparts,ensure_ascii=False,indent=2),encoding='utf8')
with (ROOT/'BOM_DRAFT.csv').open('w',encoding='utf-8-sig',newline='') as f:
    w=csv.writer(f);w.writerow(['Ref','Value','Footprint','Status'])
    for c in allparts:w.writerow([c['ref'],c['value'],c['fp'],'ENGINEERING CANDIDATE / NOT ORDER LIST'])
print('Components',len(allparts),'nets',len({n for c in allparts for n in c['nets'].values() if n}))
(ROOT/'WheelsDraft.kicad_sym').write_text('(kicad_symbol_lib (version 20231120) (generator "wheels_integrated") '+'\n'.join(lib_symbol(n,False) for n in SYMBOLS)+')',encoding='utf8')
(ROOT/'sym-lib-table').write_text('(sym_lib_table (version 7) (lib (name "WheelsDraft")(type "KiCad")(uri "${KIPRJMOD}/WheelsDraft.kicad_sym")(options "")(descr "Local symbols")))',encoding='utf8')







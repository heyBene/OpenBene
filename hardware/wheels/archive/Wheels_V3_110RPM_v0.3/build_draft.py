"""Generate a self-contained KiCad component-placement draft, not a connected circuit.

No production footprints or net connections are inferred. All symbols are local,
drawn from functional requirements and the cited manufacturer pin tables.
"""
from __future__ import annotations
import csv
import json
import math
import re
import uuid
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent
PROJECT = 'Wheels_V3'
VERSION = 20231120  # KiCad 8 schematic format, readable by newer KiCad releases.
NS = uuid.UUID('51a40156-06f2-4648-8930-b760fd404bb0')
def uid(key): return str(uuid.uuid5(NS, key))
def q(s): return json.dumps(str(s), ensure_ascii=False)
def num(x): return f'{x:.4f}'.rstrip('0').rstrip('.') if x else '0'
def effects(size=1.27, justify='', hide=False):
    return f'(effects (font (size {num(size)} {num(size)}))' + (f' (justify {justify})' if justify else '') + (' hide' if hide else '') + ')'
def prop(name, value, x, y, hide=False, size=1.27):
    return f'(property {q(name)} {q(value)} (at {num(x)} {num(y)} 0) {effects(size, hide=hide)})'

SYMBOLS = {}
def define(name, w, h, pins, kind='box', prefix='U', ds='', desc='', show_pin_names=True, show_pin_numbers=True):
    SYMBOLS[name] = dict(name=name,w=w,h=h,pins=pins,kind=kind,prefix=prefix,ds=ds,desc=desc,show_pin_names=show_pin_names,show_pin_numbers=show_pin_numbers)
    return name

def pin(number, name, x, y, angle, typ='passive', length=5.08):
    return dict(number=str(number),name=name,x=x,y=y,angle=angle,typ=typ,length=length)

# Numbering here means P1/P2 on the Waveshare reference schematic, NOT GPIO number.
p1 = ['3V3','3V3','EN','GPIO4','GPIO5','GPIO6','GPIO7','GPIO15','GPIO16','GPIO17','GPIO18','GPIO8','GPIO3_STRAP','GPIO46_STRAP','GPIO9','GPIO10','GPIO11','GPIO12','GPIO13','GPIO14','5V','GND']
p2 = ['GND','GPIO43_TXD0','GPIO44_RXD0','GPIO1','GPIO2','GPIO42','GPIO41','GPIO40','GPIO39','GPIO38_RGB','NC_R8_IO37','NC_R8_IO36','NC_R8_IO35','GPIO0_STRAP','GPIO45_STRAP','GPIO48','GPIO47','GPIO21','GPIO20_USB_DP','GPIO19_USB_DM','GND','GND']
mpins=[]
for side, names in [('P1',p1),('P2',p2)]:
    for i,name in enumerate(names):
        typ = 'no_connect' if name.startswith('NC_R8') else ('passive' if name in ('3V3','5V','GND') else ('input' if name=='EN' else 'bidirectional'))
        mpins.append(pin(f'{side}_{i+1:02}',name,(-38.1 if side=='P1' else 38.1),26.67-i*2.54,(0 if side=='P1' else 180),typ))
define('ESP32_S3_DEVKIT_NXR8',66.04,60.96,mpins,ds='https://files.waveshare.com/upload/e/e1/ESP32-S3-DEV-KIT-N8R8-schematic.pdf',desc='Existing plug-in development board. P1/P2 numbering follows the reference schematic. Verify actual header orientation/spacing before footprint creation.')
define('DRV8870_DDA',25.4,30.48,[
    pin(3,'IN1',-17.78,10.16,0,'input'),pin(2,'IN2',-17.78,5.08,0,'input'),pin(4,'VREF',-17.78,-2.54,0,'input'),pin(1,'GND',-17.78,-10.16,0,'power_in'),
    pin(5,'VM',17.78,10.16,180,'power_in'),pin(6,'OUT1',17.78,5.08,180,'output'),pin(8,'OUT2',17.78,0,180,'output'),pin(7,'ISEN',17.78,-5.08,180,'passive'),pin(9,'EP_GND',17.78,-10.16,180,'power_in')],ds='https://www.ti.com/lit/ds/symlink/drv8870.pdf',desc='DDA package. Symbol pad 9 denotes the exposed thermal pad; confirm numbering against selected footprint. No production footprint assigned.')
define('INA219_SOIC8',25.4,25.4,[
    pin(8,'IN+',-17.78,7.62,0,'input'),pin(7,'IN-',-17.78,2.54,0,'input'),pin(5,'VS',-17.78,-2.54,0,'power_in'),pin(6,'GND',-17.78,-7.62,0,'power_in'),
    pin(3,'SDA',17.78,7.62,180,'bidirectional'),pin(4,'SCL',17.78,2.54,180,'input'),pin(2,'A0',17.78,-2.54,180,'input'),pin(1,'A1',17.78,-7.62,180,'input')],ds='https://www.ti.com/lit/ds/symlink/ina219.pdf',desc='SOIC-8 pin map, not SOT-23 pin map. Candidate INA219AIDR. Shunt, filtering, address straps and calibration pending.')
for n in [2,3,4,6]:
    h=max(10.16,(n+1)*2.54)
    define(f'Connector_{n}P_TBD',10.16,h,[pin(i+1,str(i+1),-10.16,(n-1)*1.27-i*2.54,0) for i in range(n)],prefix='J',desc='Generic connector. Physical pin order, current rating, pitch and footprint are TBD.',show_pin_names=False)
define('R',2.54,7.62,[pin(1,'',0,7.62,270,length=3.81),pin(2,'',0,-7.62,90,length=3.81)],kind='resistor',prefix='R',show_pin_names=False,show_pin_numbers=False)
define('C',5.08,2.54,[pin(1,'',0,6.35,270,length=5.08),pin(2,'',0,-6.35,90,length=5.08)],kind='capacitor',prefix='C',show_pin_names=False,show_pin_numbers=False)
define('Fuse_TBD',2.54,7.62,[pin(1,'',0,7.62,270,length=3.81),pin(2,'',0,-7.62,90,length=3.81)],kind='fuse',prefix='F',show_pin_names=False,show_pin_numbers=False)
define('TVS_TBD',5.08,5.08,[pin(1,'',0,7.62,270,length=5.08),pin(2,'',0,-7.62,90,length=5.08)],kind='tvs',prefix='D',show_pin_names=False,show_pin_numbers=False)
define('BUCK_FUNCTION_ONLY',35.56,20.32,[pin('IN+','IN+',-22.86,5.08,0),pin('IN-','IN-',-22.86,-5.08,0),pin('OUT+','OUT+',22.86,5.08,180),pin('OUT-','OUT-',22.86,-5.08,180)],prefix='M',desc='Functional block only, NOT a selected regulator or physical module pin map. Excluded from PCB and purchase BOM.')
define('URT1_OFFBOARD_FUNCTION',35.56,35.56,[pin('TX','UART_TX',-22.86,10.16,0),pin('RX','UART_RX',-22.86,2.54,0),pin('VCC','LOGIC_VCC',-22.86,-5.08,0),pin('GND','GND',-22.86,-12.7,0),pin('V1','V1_SERVO',22.86,10.16,180),pin('SG','SERVO_GND',22.86,2.54,180),pin('S','SCS_BUS',22.86,-5.08,180)],prefix='M',ds='https://files.seeedstudio.com/products/Feetech/URT-1%E4%B8%AD%E6%96%87%E4%BD%BF%E7%94%A8%E8%AF%B4%E6%98%8E.pdf',desc='Existing external URT-1. Functional ports only, not its physical pin order. Excluded from PCB and purchase BOM.')

def lib_symbol(name, qualified=True):
    s=SYMBOLS[name]; w=s['w']/2; h=s['h']/2
    a=[f'(symbol {q("WheelsDraft:"+name if qualified else name)}',
       f'(pin_names (offset 0.762){" hide" if not s["show_pin_names"] else ""})']
    if not s['show_pin_numbers']: a.append('(pin_numbers hide)')
    a += ['(in_bom yes) (on_board yes)', prop('Reference',s['prefix'],0,h+5.08),prop('Value',name,0,h+2.54),prop('Footprint','',0,0,True),prop('Datasheet',s['ds'],0,0,True),prop('Description',s['desc'],0,0,True)]
    graphics=[]
    def line(x1,y1,x2,y2): return f'(polyline (pts (xy {num(x1)} {num(y1)}) (xy {num(x2)} {num(y2)})) (stroke (width 0.254) (type default)) (fill (type none)))'
    if s['kind']=='capacitor': graphics=[line(-2.54,1.27,2.54,1.27),line(-2.54,-1.27,2.54,-1.27)]
    elif s['kind']=='tvs':
        # Unselected protection candidate: a two-terminal rectangular placeholder,
        # deliberately not a diode polarity claim or a selected TVS package.
        graphics=[f'(rectangle (start -2.54 2.54) (end 2.54 -2.54)(stroke (width 0.254) (type default))(fill (type none)))']
    else:
        graphics=[f'(rectangle (start {num(-w)} {num(h)}) (end {num(w)} {num(-h)})(stroke (width 0.254) (type default))(fill (type {"background" if s["kind"]=="box" else "none"})))']
        if s['kind']=='fuse': graphics.append(line(0,h,0,-h))
    a.append(f'(symbol {q(name+"_0_1")} '+ '\n'.join(graphics)+')')
    pins=[]
    for p in s['pins']:
        pins.append(f'(pin {p["typ"]} line (at {num(p["x"])} {num(p["y"])} {p["angle"]}) (length {num(p["length"])}) (name {q(p["name"])} {effects(1.016)}) (number {q(p["number"])} {effects(0.889)}))')
    a.append(f'(symbol {q(name+"_1_1")} '+ '\n'.join(pins)+')')
    return '\n'.join(a)+')'

SHEETS=[]
def sheet(filename,title,number):
    obj=dict(filename=filename,title=title,number=number,uuid=uid(filename),root_sheet_uuid=uid('link:'+filename),components=[],texts=[])
    SHEETS.append(obj); return obj
def text(s,x,y,message,size=1.27): s['texts'].append((x,y,message,size))
def place(s,name,ref,value,x,y,role,status,external=False):
    x=round(x/1.27)*1.27; y=round(y/1.27)*1.27
    s['components'].append(dict(name=name,ref=ref,value=value,x=x,y=y,role=role,status=status,external=external))

ctrl=sheet('01_Controller_Interfaces.kicad_sch','Controller, existing servo converter and interfaces',2)
text(ctrl,15,15,'01  主控与外设 / CONTROLLER & INTERFACES',2.54)
text(ctrl,15,25,'元器件摆放草稿；本页没有电气连线。GPIO 提案与连接器针序均未冻结。',1.524)
place(ctrl,'ESP32_S3_DEVKIT_NXR8','U1','ESP32-S3-DEV-KIT-NXR8 (existing)',100,100,'保留现有主控开发板','P1/P2 参考原厂图；实物方向、排距及封装待确认')
text(ctrl,15,146,'U1 的 P1_xx / P2_xx 对应原厂图的两组排针编号，并非 GPIO 编号。\nGPIO35/36/37 在 R8 方案中保留为 NC；19/20、43/44、38 保留现有 USB/UART/RGB。\n板载 3.3V 稳压器已包含在开发板中；外围 3.3V 负载及 USB 供电切换仍需核定。',1.27)
place(ctrl,'Connector_4P_TBD','J3','URT1_UART_LOGIC / ORDER_TBD',230,75,'舵机转换模块逻辑接口','信号集合 TX/RX/GND/逻辑电源；逻辑电源接法及针序待确认')
place(ctrl,'Connector_2P_TBD','J4','URT1_SERVO_POWER / TBD',230,125,'URT-1 V1 动力供电接口','VSERVO 电压、电流及针序待确认')
place(ctrl,'URT1_OFFBOARD_FUNCTION','M1','URT-1 (EXISTING / OFFBOARD)',340,95,'外置舵机转换板，仅功能参考','不是主板采购件；不代表 URT-1 物理针序',True)
text(ctrl,273,143,'M1 为外部现有模块，仅画功能端口。\n保留现有两只 SCS 总线舵机；逻辑电平与动力电源分别确认。',1.27)
place(ctrl,'Connector_3P_TBD','J5','HALL / ORDER_TBD',80,210,'iPad 在位模拟霍尔接口','传感器供电、GND、ADC 输出；针序及输出电压待确认')
place(ctrl,'R','R10','TBD / HALL SERIES',130,210,'霍尔输入串联保护电阻候选','阻容值依传感器输出与 ADC 条件决定')
place(ctrl,'C','C10','TBD / HALL FILTER',170,210,'霍尔 ADC 滤波电容候选','参数待确认')
text(ctrl,15,238,'霍尔接口不包含防跌落传感器。R10/C10 为待评审输入网络，尚未连接。',1.27)
place(ctrl,'Connector_3P_TBD','J6','RELAY_CTRL / ORDER_TBD',235,210,'外部继电器模块控制接口','模块供电、控制电平和触点控制对象待确认；不直接驱动线圈')
text(ctrl,276,184,'GPIO 提案（仅旁注，未接入网络）\n左驱动 IN1/IN2: 8 / 9\n右驱动 IN1/IN2: 10 / 11\n左编码器 A/B: 15 / 16\n右编码器 A/B: 13 / 14\n舵机 TX/RX: 6 / 5\nINA219 SDA/SCL: 17 / 18\n霍尔 ADC: 4；继电器控制: 7',1.27)

mot=sheet('02_Motor_Drivers.kicad_sch','Two DRV8870 motor drivers and encoder interfaces',3)
text(mot,15,15,'02  双电机驱动 / TWO DRV8870 CHANNELS',2.54)
text(mot,15,25,'对应两只 JGB37-520 DC12V 110 RPM (90:1) 带编码器电机；驱动集成在主板。',1.524)
for ch,y,ur,jr,rs,rt,rb,cc,cb in [('L',90,'U2','J1','R1','R2','R3','C1','C2'),('R',200,'U3','J2','R4','R5','R6','C3','C4')]:
    label='左' if ch=='L' else '右'
    place(mot,'DRV8870_DDA',ur,'DRV8870DDAR / '+ch,80,y,label+'电机 H 桥驱动','引脚表已对照 TI DDA 数据手册；功率及散热仍需核定')
    place(mot,'R',rs,'TBD / '+ch+' ISEN',155,y+15,label+'驱动限流采样电阻','不能仅凭旧 BOM 定值；需结合启动/堵转及 VREF 核定')
    place(mot,'R',rt,'TBD / '+ch+' VREF TOP',155,y-25,label+'驱动 VREF 网络上臂候选','VREF 来源及限流阈值待定')
    place(mot,'R',rb,'TBD / '+ch+' VREF BOTTOM',220,y-25,label+'驱动 VREF 网络下臂候选','VREF 来源及限流阈值待定')
    place(mot,'C',cc,'100n / VOLTAGE_TBD',220,y+15,label+'驱动 VM 去耦电容','100n 按驱动手册；介质、耐压及封装待定')
    place(mot,'C',cb,'TBD / VM BULK',275,y+15,label+'驱动母线储能电容','容量、耐压、ESR 与纹波能力待定')
    place(mot,'Connector_6P_TBD',jr,'MOTOR_'+ch+' / 110 RPM / 6P TBD',350,y,label+' JGB37-520 12 V 110 RPM 电机及编码器六线接口','90:1，编码器优先验证 3.3 V，针序、型号和电平待确认')
    text(mot,292,y+28,'六线功能集合：\n电机两端、编码器 VCC/GND、C1/C2。\n图中 1~6 仅为占位编号，未定义线序。',1.27)
text(mot,15,36,'选型参考    单台空载 110 RPM，额定负载约 85 RPM。单台电流参考值为空载 0.15 A、额定 0.65 A、堵转 2.4 A。限流值待核定。',1.27)
text(mot,15,44,'测速参考    每相 11 周期 × 90 × A 相双边沿 = 1980 次/输出轴转，B 相判向。左右轮分别标定。',1.27)
text(mot,15,251,'商家线束编号    1 M+    2 VCC    3 A    4 B    5 GND    6 M-    仅供核线，J1 / J2 的物理针序待确认。',1.27)
text(mot,15,262,'编码器优先验证 3.3 V 供电。核对两相输出电平和上拉需求后再连接 MCU。\nDRV8870 的峰值电流参数不能当成可持续电流；电机负载、限流、铜箔和散热需一起核定。',1.27)

pwr=sheet('03_Power_Monitor.kicad_sch','Power entry, current monitor and regulator placeholders',4)
text(pwr,15,15,'03  电源与电量检测 / POWER & CURRENT MONITOR',2.54)
text(pwr,15,25,'电池沿用；开关、充电电极及充电器通路等待文字确认。没有 iPad 供电输出。',1.524)
for ref,value,x,role in [('J7','BATTERY / ORDER_TBD',45,'原电池输入'),('J8','SWITCH / FUNCTION_TBD',115,'外部开关接口'),('J9','DOCK / PATH_TBD',185,'外部充电电极接口')]:
    place(pwr,'Connector_2P_TBD',ref,value,x,70,role,'正负、额定电流及接法未冻结；目前不连接任何电源网络')
place(pwr,'Fuse_TBD','F1','TBD / INPUT FUSE',255,70,'输入过流保护候选','额定电流、熔断特性及封装待电流预算确认')
place(pwr,'TVS_TBD','D1','TBD / BUS TVS',315,70,'电池母线瞬态保护候选','抑制形式、钳位电压、能量及封装待定')
text(pwr,15,98,'J8 尚未定义为功率开关或使能开关；J9 尚未定义为可直接接入电池的充电电路。\n反接保护、USB/电池电源切换及完整充电拓扑待确认后补画，不能按照片自行推断。',1.27)
place(pwr,'INA219_SOIC8','U4','INA219AIDR (PROPOSED)',80,158,'板载电池电流与电压检测 IC 候选','采用 SOIC-8 引脚；保留 INA219 功能，地址目标 0x40 尚未连线')
place(pwr,'R','R7','TBD / TOTAL SHUNT',160,145,'整机电流采样电阻','阻值、功率及 Kelvin 采样待核定；不能照搬旧 R100')
place(pwr,'R','R8','TBD / SDA PULLUP',225,145,'INA219 SDA 上拉候选','核对现有总线上拉后选值')
place(pwr,'R','R9','TBD / SCL PULLUP',285,145,'INA219 SCL 上拉候选','核对现有总线上拉后选值')
place(pwr,'C','C5','100n / VOLTAGE_TBD',345,145,'INA219 逻辑供电去耦','耐压及封装待定')
text(pwr,15,190,'INA219 是电流/电压监测器，不能替代电池 BMS 或充电器；总采样与两路驱动限流采样为不同电路。',1.27)
place(pwr,'BUCK_FUNCTION_ONLY','M2','5V_LOGIC REGULATOR / TBD',80,233,'5V 逻辑电源功能占位','未选芯片或模块，无物理脚位定义；排除采购 BOM',True)
place(pwr,'C','C6','TBD / LOGIC INPUT',140,233,'逻辑电源输入电容候选','依最终稳压器数据手册选型')
place(pwr,'C','C7','TBD / LOGIC OUTPUT',190,233,'逻辑电源输出电容候选','依最终稳压器数据手册选型')
place(pwr,'BUCK_FUNCTION_ONLY','M3','VSERVO REGULATOR / TBD',270,233,'舵机电源功能占位','输出电压和动态电流待舵机型号确认；无物理脚位定义',True)
place(pwr,'C','C8','TBD / SERVO INPUT',330,233,'舵机电源输入电容候选','依最终稳压器数据手册选型')
place(pwr,'C','C9','TBD / SERVO OUTPUT',380,233,'舵机电源输出电容候选','依最终稳压器数据手册选型')
text(pwr,15,264,'M2/M3 只是功能占位，不能采购或生成 PCB 封装；不继承照片中电源芯片型号，也不将舵机电源默认设为 9V。',1.27)

ROOT_UUID=uid('Wheels_V3.kicad_sch')
def header(file_id,title):
    return [f'(kicad_sch (version {VERSION}) (generator "openbene_component_draft")',f'(uuid {q(file_id)})','(paper "A3")',f'(title_block (title {q(title)}) (date "2026-12-19") (rev "0.3 PLACEMENT") (company "HeyBene / Wheels") (comment 1 "NO NETS - NO FOOTPRINTS - NOT FOR FABRICATION"))']
def sch_text(x,y,msg,size,key):
    return f'(text {q(msg)} (at {num(x)} {num(y)} 0) {effects(size,"left top")} (uuid {q(uid("text:"+key))}))'
def instance(c,s):
    d=SYMBOLS[c['name']]; x=c['x']; y=c['y']; h=d['h']/2
    off=5.08 if d['kind']=='box' else 6.35
    px=x if d['kind']=='box' else x+10.16
    py=y-h-off if d['kind']=='box' else y-3.81
    lib_id='WheelsDraft:'+c['name']; key=s['filename']+':'+c['ref']
    a=[f'(symbol (lib_id {q(lib_id)}) (at {num(x)} {num(y)} 0) (unit 1)', f'(in_bom {"no" if c["external"] else "yes"}) (on_board {"no" if c["external"] else "yes"}) (dnp no)',f'(uuid {q(uid(key))})',prop('Reference',c['ref'],px,py),prop('Value',c['value'],px,py+2.54,size=1.016),prop('Footprint','',x,y,True),prop('Datasheet',d['ds'],x,y,True),prop('Design_Status',c['status'],x,y,True),prop('Role',c['role'],x,y,True),prop('Description',d['desc'],x,y,True)]
    for p in d['pins']: a.append(f'(pin {q(p["number"])} (uuid {q(uid(key+":"+p["number"]))}))')
    path='/'+ROOT_UUID+'/'+s['root_sheet_uuid']
    a.append(f'(instances (project {q(PROJECT)} (path {q(path)} (reference {q(c["ref"])}) (unit 1))))')
    return '\n'.join(a)+')'

for s in SHEETS:
    a=header(s['uuid'],s['title']); used=list(dict.fromkeys(c['name'] for c in s['components']))
    a.append('(lib_symbols '+'\n'.join(lib_symbol(name) for name in used)+')')
    for i,(x,y,msg,size) in enumerate(s['texts']): a.append(sch_text(x,y,msg,size,s['filename']+str(i)))
    a += [instance(c,s) for c in s['components']]
    a.append(')'); (ROOT/s['filename']).write_text('\n'.join(a)+'\n',encoding='utf-8')

a=header(ROOT_UUID,'Wheels V3 - component placement review')+['(lib_symbols)']
notes=[(15,15,'WHEELS V3  元器件摆放草稿',3.048),(15,29,'可编辑 KiCad 工程 / v0.3 / 2026-12-19',1.778),(15,44,'状态：已摆放器件和接口；全部未连线；全部未分配 PCB 封装。\n本工程用于共同确认模块、I/O、接口针序和电源方案。不是可打样设计。',1.524),(15,70,'已确认范围\n两只 JGB37-520 DC12V 110 RPM (90:1) 编码器电机；双路板载 DRV8870。\n保留 ESP32-S3、INA219、双串口总线舵机、霍尔和继电器控制。\n删除麦克风阵列与防跌落；iPad 独立供电；板框目标 100 x 100 mm。',1.524),(15,111,'需要一起确定\n1. 电池/开关/充电器/充电电极的真实连接关系及电池电压范围。\n2. 电机六芯插头针序、编码器供电和输出电平。\n3. GPIO 提案、接口方向与连接器型号。\n4. 舵机供电、驱动限流、电流采样、稳压器及保护器件参数。\n5. 开发板排针尺寸、布局、安装孔与线束走向。',1.524),(15,167,'使用提示\n双击右侧层级图块进入分图，或通过左侧层级导航打开。\n每个器件都有 Design_Status 和 Role 属性，列出该项待确认内容。\n外置 URT-1 与两个稳压器功能块已从主板 BOM/PCB 排除。\n连接器 1~N 只是占位编号；旁注所列信号集合不表示物理线序。',1.524),(15,220,'核验边界\n脚本已检查文件结构、符号引脚、实例及位号一致性。\n尚未在 KiCad 中打开/运行 ERC；尚未设计 PCB、运行 DRC 或进行实物测试。\n未用未连接标记或隐藏 ERC 错误来伪装电路完成。',1.524)]
for i,(x,y,msg,size) in enumerate(notes): a.append(sch_text(x,y,msg,size,'root'+str(i)))
for i,s in enumerate(SHEETS):
    x=285; y=63+i*58
    a.append(f'(sheet (at {x} {y}) (size 110 33) (stroke (width 0.254) (type default)) (fill (color 0 0 0 0)) (uuid {q(s["root_sheet_uuid"])}) '+prop('Sheetname',f'{s["number"]-1:02} - '+['主控与外设','双电机驱动','电源与电量检测'][i],x,y-1.27)+prop('Sheetfile',s['filename'],x,y+35.56)+f'(instances (project {q(PROJECT)} (path {q("/"+ROOT_UUID)} (page {q(s["number"])})))))')
a.append('(sheet_instances (path "/" (page "1")))'); a.append(')')
(ROOT/(PROJECT+'.kicad_sch')).write_text('\n'.join(a)+'\n',encoding='utf-8')
(ROOT/(PROJECT+'.kicad_pro')).write_text(json.dumps({'meta':{'filename':PROJECT+'.kicad_pro','version':1},'text_variables':{'DESIGN_STATUS':'PLACEMENT DRAFT - NOT FOR FABRICATION'}},indent=2)+'\n',encoding='utf-8')
(ROOT/'WheelsDraft.kicad_sym').write_text('(kicad_symbol_lib (version 20231120) (generator "openbene_component_draft")\n'+'\n'.join(lib_symbol(n,False) for n in SYMBOLS)+'\n)\n',encoding='utf-8')
(ROOT/'sym-lib-table').write_text('(sym_lib_table (version 7)\n (lib (name "WheelsDraft")(type "KiCad")(uri "${KIPRJMOD}/WheelsDraft.kicad_sym")(options "")(descr "Local component placement draft"))\n)\n',encoding='utf-8')

# Read back the files: structural parsing and preview use the written schematic,
# not an independent drawing or a bitmap masquerading as an editable design.
def parse_sexpr(path):
    raw=path.read_text(encoding='utf-8')
    tokens=re.findall(r'"(?:\\.|[^"\\])*"|[()]|[^\s()]+',raw)
    stack=[]; result=[]
    for tok in tokens:
        if tok=='(':
            node=[]
            (stack[-1] if stack else result).append(node); stack.append(node)
        elif tok==')':
            if not stack: raise ValueError(f'{path.name}: unexpected )')
            stack.pop()
        else:
            if not stack: raise ValueError(f'{path.name}: token outside root')
            stack[-1].append(json.loads(tok) if tok.startswith('"') else tok)
    if stack or len(result)!=1: raise ValueError(f'{path.name}: unmatched parentheses or root')
    return result[0]
def children(node,key): return [x for x in node if isinstance(x,list) and x and x[0]==key]
def first(node,key,default=None): return next(iter(children(node,key)),default)
def props(node): return {p[1]:p for p in children(node,'property')}
def walk(node):
    if isinstance(node,list):
        yield node
        for x in node:
            if isinstance(x,list): yield from walk(x)

schematic_paths=[ROOT/(PROJECT+'.kicad_sch')]+[ROOT/s['filename'] for s in SHEETS]
parsed={p.name:parse_sexpr(p) for p in schematic_paths}
library=parse_sexpr(ROOT/'WheelsDraft.kicad_sym')
parse_sexpr(ROOT/'sym-lib-table')
refs=[]; all_uuids=[]; wire_count=0; footprint_count=0; pin_count=0
for filename,tree in parsed.items():
    assert tree[0]=='kicad_sch'
    wire_count+=len(children(tree,'wire'))
    assert not children(tree,'no_connect')
    lib={n[1]:n for n in children(first(tree,'lib_symbols'),'symbol')}
    for n in walk(tree):
        if n and n[0]=='uuid': all_uuids.append(n[1])
    for obj in children(tree,'symbol'):
        p=props(obj); ref=p['Reference'][2]; refs.append(ref)
        lib_id=first(obj,'lib_id')[1]; assert lib_id in lib
        lp=[z for sub in children(lib[lib_id],'symbol') for z in children(sub,'pin')]
        pn={first(z,'number')[1] for z in lp}; assert len(pn)==len(lp)
        assert pn=={z[1] for z in children(obj,'pin')}
        pin_count+=len(lp); footprint_count+=bool(p['Footprint'][2])
        ox,oy,_=get_position=tuple(float(v) for v in first(obj,'at')[1:4])
        for lpin in lp:
            pos=first(lpin,'at'); gx=ox+float(pos[1]); gy=oy-float(pos[2])
            assert abs(gx/1.27-round(gx/1.27))<1e-6
            assert abs(gy/1.27-round(gy/1.27))<1e-6
        inst=first(first(first(obj,'instances'),'project'),'path')
        assert first(inst,'reference')[1]==ref
        target=next(s for s in SHEETS if s['filename']==filename)
        assert inst[1]=='/'+ROOT_UUID+'/'+target['root_sheet_uuid']
    for sh in children(tree,'sheet'):
        assert props(sh)['Sheetfile'][2] in parsed
assert len(refs)==len(set(refs))
assert len(all_uuids)==len(set(all_uuids))
assert wire_count==0 and footprint_count==0
assert len(mpins)==44
# Separate manufacturer pin-table assertions, including the easy-to-confuse INA219 package variant.
assert {p['number']:p['name'] for p in SYMBOLS['DRV8870_DDA']['pins']}=={'1':'GND','2':'IN2','3':'IN1','4':'VREF','5':'VM','6':'OUT1','7':'ISEN','8':'OUT2','9':'EP_GND'}
assert {p['number']:p['name'] for p in SYMBOLS['INA219_SOIC8']['pins']}=={'1':'A1','2':'A0','3':'SDA','4':'SCL','5':'VS','6':'GND','7':'IN-','8':'IN+'}

fields=['Sheet','Reference','Value','Role','Design_Status','PCB_BOM_Status','Footprint']
with (ROOT/'Component_Review.csv').open('w',encoding='utf-8-sig',newline='') as f:
    writer=csv.DictWriter(f,fieldnames=fields); writer.writeheader()
    for s in SHEETS:
        for c in s['components']:
            writer.writerow(dict(Sheet=s['filename'],Reference=c['ref'],Value=c['value'],Role=c['role'],Design_Status=c['status'],PCB_BOM_Status=('EXCLUDED: functional/external block' if c['external'] else 'DRAFT: not an order list'),Footprint='UNASSIGNED'))
with (ROOT/'U1_Header_Reference.csv').open('w',encoding='utf-8-sig',newline='') as f:
    w=csv.writer(f); w.writerow(['Draft_Pin_Number','Reference_Schematic_Header','Reference_Pin','Signal','Status'])
    for side,names in [('P1',p1),('P2',p2)]:
        for i,name in enumerate(names): w.writerow([f'{side}_{i+1:02}',side,i+1,name,'原厂图对应；实物方向与尺寸待确认'])

# Minimal renderer for exactly the primitives used in these files. Preview only;
# this is explicitly not a KiCad export and cannot replace ERC or a KiCad open check.
SCALE=6
font_path=Path('C:/Windows/Fonts/msyh.ttc')
if not font_path.exists(): font_path=Path('C:/Windows/Fonts/simhei.ttf')
def font(mm): return ImageFont.truetype(str(font_path),max(7,round(mm*SCALE*1.35)))
def point(x,y): return (round(x*SCALE),round(y*SCALE))
def getat(node):
    p=first(node,'at'); return float(p[1]),float(p[2]),float(p[3]) if len(p)>3 else 0
def fsize(node):
    e=first(node,'effects'); return float(first(first(e,'font'),'size')[1]) if e else 1.27
def draw_text(d,x,y,msg,size,color,align='left',top=True):
    f=font(size); xy=point(x,y)
    if '\n' in msg:
        d.multiline_text(xy,msg,font=f,fill=color,spacing=max(1,int(size*SCALE*.5)),align=align,anchor='la')
    else: d.text(xy,msg,font=f,fill=color,anchor=('mm' if align=='center' else 'la'))

preview_images=[]
for filename,tree in parsed.items():
    img=Image.new('RGB',(420*SCALE,297*SCALE),'white'); d=ImageDraw.Draw(img)
    d.rectangle([point(8,8),point(412,284)],outline='#ccd2d8',width=1)
    draw_text(d,10,288,'PLACEMENT DRAFT - NO NETS / FOOTPRINTS | scripted preview; not KiCad export',1.27,'#9a3412')
    lib={n[1]:n for n in children(first(tree,'lib_symbols'),'symbol')}
    for sh in children(tree,'sheet'):
        x,y,_=getat(sh); size=first(sh,'size'); w,h=float(size[1]),float(size[2])
        d.rectangle([point(x,y),point(x+w,y+h)],fill='#f0f8ff',outline='#2563a5',width=2)
        for p in children(sh,'property'):
            px,py,_=getat(p); draw_text(d,px,py,p[2],fsize(p),'#244b76')
    for obj in children(tree,'symbol'):
        x,y,_=getat(obj); ls=lib[first(obj,'lib_id')[1]]
        for sub in children(ls,'symbol'):
            for r in children(sub,'rectangle'):
                st=first(r,'start'); en=first(r,'end')
                filled=first(first(r,'fill'),'type')[1]=='background'
                d.rectangle([point(x+float(st[1]),y-float(st[2])),point(x+float(en[1]),y-float(en[2]))],fill='#fff9de' if filled else None,outline='#8b2e28',width=2)
            for ln in children(sub,'polyline'):
                pts=children(first(ln,'pts'),'xy'); d.line([point(x+float(p[1]),y-float(p[2])) for p in pts],fill='#8b2e28',width=2)
            for pinobj in children(sub,'pin'):
                px,py,a=getat(pinobj); le=float(first(pinobj,'length')[1]); rad=math.radians(a)
                ex=px+le*math.cos(rad); ey=py+le*math.sin(rad)
                d.line([point(x+px,y-py),point(x+ex,y-ey)],fill='#8b2e28',width=2)
                names=first(ls,'pin_names'); numbers=first(ls,'pin_numbers',[])
                if names and 'hide' not in names:
                    name=first(pinobj,'name')[1]
                    fx=x+ex+(0.7 if a==0 else -0.7); fy=y-ey
                    d.text(point(fx,fy),name,font=font(1.016),fill='#256b40',anchor='lm' if a==0 else 'rm')
                if 'hide' not in numbers:
                    nm=first(pinobj,'number')[1]; draw_text(d,x+(px+ex)/2,y-(py+ey)/2-1.1,nm,0.889,'#735a91','center')
        for p in children(obj,'property'):
            e=first(p,'effects')
            if e and 'hide' in e: continue
            px,py,_=getat(p); draw_text(d,px,py,p[2],fsize(p),'#1f4c77','center')
    for t in children(tree,'text'):
        x,y,_=getat(t); draw_text(d,x,y,t[1],fsize(t),'#283548')
    preview=ROOT/(Path(filename).stem+'_preview.png'); img.save(preview); preview_images.append(img)
preview_images[0].save(ROOT/'Schematic_Review_Preview.pdf',save_all=True,append_images=preview_images[1:],resolution=SCALE*25.4)

report={'schematic_files':len(parsed),'placed_components':len(refs),'symbol_pin_instances':pin_count,'unique_uuid_count':len(all_uuids),'wire_count':wire_count,'assigned_footprints':footprint_count,'all_references_unique':True,'library_and_instance_pin_sets_match':True,'hierarchical_paths_and_files_match':True,'checks':'Script syntax/structure and explicit manufacturer pin-table cross-checks only. NOT an EDA/ERC/DRC or hardware test.','kicad_open_test':'NOT RUN - KiCad not installed at generation time','erc':'NOT RUN - intentionally unconnected component-placement draft','pcb_drc':'NOT APPLICABLE - no PCB generated'}
(ROOT/'Validation_Report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps(report,ensure_ascii=False,indent=2))

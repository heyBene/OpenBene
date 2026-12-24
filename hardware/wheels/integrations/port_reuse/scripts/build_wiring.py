"""Create printable wiring plan and editable CSV. Does not edit firmware/PCB."""
from pathlib import Path
import csv
import hashlib
import json
import re
import fitz

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'wiring'
OUT.mkdir(exist_ok=True)
FONT='C:/Windows/Fonts/msyh.ttc'
font=fitz.Font(fontfile=FONT)
HEAD=['线号','线色','出发端针脚','到达端针脚','用途与条件']

signal=[
 ['T1','红','底板 CN8-2 / 3V3','ToF VIN / 第1脚','3.3 V 候选。模块电压、电平及电源余量未确认前不接电'],
 ['T2','黑','底板 CN8-3 / GND','ToF GND / 第2脚','电源与信号参考地'],
 ['T3','蓝','底板 CN8-4 / GPIO15','ToF SDA/MOSI / 第3脚','I2C SDA 候选，模块接口须兼容 3.3 V'],
 ['T4','绿','底板 CN8-5 / GPIO2','ToF SCL/CLK / 第4脚','I2C SCL 候选，GPIO2 有下载启动条件'],
 ['U1','黄','底板 CN3-4 / GPIO23','URT-1 UART 排针 TXD','ESP32 发送 → URT 接收。按飞特 MCU 同名连接约定'],
 ['U2','白','底板 CN4-4 / GPIO36','URT-1 UART 排针 RXD','URT 发送 → ESP32 接收。信号电平选 3V3'],
 ['U3','黑','底板 CN3-5 / GND','URT-1 UART 排针 GND','逻辑共地，舵机动力负线另接'],
 ['L1','紫','底板 CN5-9 / +5V 分支','URT-1 UART 排针 5V','逻辑 5 V。以匹配手册版本为前提，不是动力电源'],
]
power=[
 ['P1','红','原版 12 V 电池输出 +','Y 分线公共正端','保留原电池插头、保护与总开关连接'],
 ['P2','黑','原版 12 V 电池输出 -','Y 分线公共负端','原电池负极'],
 ['P3','红','Y 分线 A 路 +','底板原电池输入 +','沿用原厂电源线与原插座，不改变插头极性'],
 ['P4','黑','Y 分线 A 路 -','底板原电池输入 -','沿用原厂电源线，DC 插头极性按原线核对'],
 ['P5','红','Y 分线 B 路 +','舵机 DC-DC 的 IN+','输入按三串锂电最大 12.6 V 及瞬态选型'],
 ['P6','黑','Y 分线 B 路 -','舵机 DC-DC 的 IN-','电源负极'],
 ['P7','橙','舵机 DC-DC 的 OUT+','URT-1 SCS 动力端 V1 / V','暂定稳压 7.4 V，须核对舵机额定与稳压器电流'],
 ['P8','黑','舵机 DC-DC 的 OUT-','URT-1 SCS 动力端 G','动力回流，独立电源线，不经 GPIO 线束'],
 ['S1','按原线','URT-1 SCS 三针口 G','俯仰舵机 G / 电源负','保留原厂舵机线，按 G/V/S 标记核对'],
 ['S2','按原线','URT-1 SCS 三针口 V1 / V','俯仰舵机 V / 电源正','电压来自 P7，禁止接到 UART 5V 排针'],
 ['S3','按原线','URT-1 SCS 三针口 S','俯仰舵机 S / 总线','单线半双工信号，不与电源线互换'],
]
front_names=['GND','UART0 RX / GPIO3','UART0 TX / GPIO1','GND','BOOT / GPIO0','EN / RESET','ECHO / GPIO14','TRIG / GPIO12','+5V','+5V']
front=[[f'F{i}','按原线',f'底板 CN5-{i}',f'CH340G 前板 CN4-{i}',name] for i,name in enumerate(front_names,1)]
motor=[]
for ref,side,prefix,gpio in [('CN1','左轮','ML',21),('CN2','右轮','MR',35)]:
 for pin,target,note in [
  (1,'电机绕组一端','DRV8870 功率输出 OUT1'),
  (2,'编码器 VCC','底板 3.3 V，须匹配电机编码器'),
  (3,'编码器另一相','原板未接 MCU，仅保留原线束时贯通至此'),
  (4,'编码器测量相',f'原板送 GPIO{gpio}，A/B 或 C1/C2 标注按实物核对'),
  (5,'编码器 GND','系统地'),
  (6,'电机绕组另一端','DRV8870 功率输出 OUT2，不能当 GND'),
 ]:
  motor.append([f'{prefix}{pin}','按原线',f'底板 {ref}-{pin}',f'{side} {target}',note])

all_rows=[('ToF与舵机信号',r) for r in signal]+[('电源与俯仰舵机',r) for r in power]+[('底板与前板',r) for r in front]+[('两只电机',r) for r in motor]
with (OUT/'OpenBot_520_完整接线表.csv').open('w',newline='',encoding='utf-8-sig') as f:
 w=csv.writer(f);w.writerow(['线束分组']+HEAD)
 for group,row in all_rows:w.writerow([group]+row)

notes=[
 '本表是原板不改动的线束规划。ToF 供电、电平和默认控制脚，以及舵机本体和稳压器额定参数尚未确认，相关行不是上电放行。',
 '使用原版标称 12 V 电池。若为常规三串锂电，满电约 12.6 V。舵机支路默认采用非隔离 DC-DC 降压，输出暂定 7.4 V。',
 '软件完全未改。现有 OpenBot 固件仍把 GPIO23/36 当测速、GPIO15/2 当状态灯，新接线不会自动获得舵机或 ToF 功能。',
 '原固件未适配前，应先断开 T3/T4/U1/U2 的外设端并绝缘，避免状态灯输出与 ToF I2C 输出冲突。可先完成线束制作和断电通断核对。',
 'ToF 只接 VIN/GND/SDA/SCL 四根线。其 LPn、NCS、SPI_I2C_N 必须已由模块板正确配置，不能把未确认的控制脚悬空当作默认可用。',
 'URT-1 MCU 接口依飞特官方约定 TX-TX、RX-RX、5V-5V、GND-GND。当前实物版本仍需按丝印和信号方向核对，不依据排针从左或从上数。',
 'URT-1 的信号电平开关选 3V3。UART 的 5V 脚是逻辑电源，SCS 的 V1/V 是动力电源。URT USB 在本 MCU 接线方案中不接电脑，避免额外串口主机接入。',
 'L1 通过十针对插转接线分支取逻辑 5 V，地回路使用 U3，F1-F10 原连接全部保留。不得把两个独立电源输出并在一起，USB 同时接入时需核对原板电源选择及回供关系。',
 'CN8 原状态灯板拔下。CN8-1 为电机 VM 电源，绝不接 ToF。CN8-6 是 BOOT，不使用。',
 'GPIO2、GPIO15 为启动配置脚。ToF 上拉会影响 UART 下载进入条件，后续下载时可先拔下 ToF。模块复位期间的电平仍需检查。',
 '两个后电机口只取 CN3-4、CN4-4 和 CN3-5，其他孔位不压端子。CN3/CN4 的 1、6 脚是带功率的 H 桥输出，必须空置。',
 '两轮使用前部 CN1/CN2，保留匹配的原六芯线束。不同 520 电机批次的线序可能不同，不能仅凭同为六针就插接。',
 '原 V1C 每轮仅把一个编码器信号送 MCU，另一相没有接到 MCU。本接线没有保留此前 Wheels 的双相硬件判向。',
 '电池和舵机动力负线直接回到电源分支，不通过细信号地线承载堵转电流。稳压器额定电流、动力线径和保险值待舵机实际电流确定。',
 '本表依据原厂 Gerber/贴片坐标及 27 项静态网络核对。没有实物通断、上电或功能测试，也未修改原始 PCB、生产文件或固件。',
]
sources=[
 ('OpenBot PCB 生产资料','https://github.com/ob-f/OpenBot/tree/master/body/rtr/pcb'),
 ('ESP32-WROOM-32UE 模组手册','https://documentation.espressif.com/esp32-wroom-32e_esp32-wroom-32ue_datasheet_en.pdf'),
 ('飞特官方 MCU 接线约定','https://www.feetechrc.com/Data/feetechrc/upload/file/20201127/start%20%20tutorial201015.pdf'),
 ('URT-1 供电与端口手册','https://files.seeedstudio.com/products/Feetech/URT-1%E4%B8%AD%E6%96%87%E4%BD%BF%E7%94%A8%E8%AF%B4%E6%98%8E.pdf'),
 ('VL53L8CX 芯片手册','https://www.st.com/resource/en/datasheet/vl53l8cx.pdf'),
]

def mdtable(rows):
 return '| '+' | '.join(HEAD)+' |\n|'+ '|'.join(['---']*5)+'|\n'+''.join('| '+' | '.join(r)+' |\n' for r in rows)

text='# OpenBot 520 原板完整接线表 v1.0\n\n'
text+='适用板卡为 ESP32 Base Board V1C 与 SensorBoardFront CH340G V1。电池为原版标称 12 V，两只电机用 CN1/CN2，俯仰舵机和接口板沿用。只制作线束，不修改板卡和软件。\n\n'
text+='**状态为线束规划，尚未上电验证。ToF 的 T1/T3/T4 及舵机的 P7/L1 仍含待确认项。原固件未适配时不要把新增信号线接入上电运行。**\n\n'
for title,rows in [('ToF 与舵机信号线',signal),('电池分支、稳压与舵机三芯线',power),('底板与 CH340G 前板十芯线',front),('两只电机六芯线',motor)]:
 text+='## '+title+'\n\n'+mdtable(rows)+'\n'
text+='## 插头与定位\n\n'
text+='- CN8 是 1.25 mm 六针状态灯接口。CN3/CN4 是 PH 2.0 mm 六针电机接口。CN5/CN4 前板连线为 1.25 mm 十针接口。具体扣位和端子型号按原连接器核对。\n'
text+='- 针号是 PCB 焊盘号。PDF 的定位图从元件面看，方焊盘标 1，不能把插头线尾视图照搬为同一左右顺序。\n'
text+='- 原电池插头和舵机三芯线沿用原厂成品线。资料无法确定当前电池插头规格、极性与舵机线束的实际序号，故按原插头及 G/V/S 丝印逐线对照，未猜测物理插头序号。\n'
text+='- ToF 插针按商品正面丝印顺序 VIN、GND、SDA/MOSI、SCL/CLK、MISO、LPn、INT、NCS、SPI_I2C_N 编为 1-9，以实物丝印优先。\n\n'
text+='## 供电、启用条件与未接针脚\n\n'+''.join(f'{i}. {s}\n' for i,s in enumerate(notes,1))
text+='\nToF 第5-9脚不接主控线，必须先确认板载默认配置。前板两个三针碰撞接口保持原用途，不接 ToF。底板灯口 CN6/CN7/CN12/CN13 不接舵机动力。URT-1 UART 的 DTR 不接，SMS 的 A/B 接口不接原 SCS 舵机。\n\n'
text+='## 来源\n\n'+''.join(f'- [{name}]({url})\n' for name,url in sources)
(OUT/'OpenBot_520_完整接线表.md').write_text(text,encoding='utf-8')

# Verify the explicitly routed GPIOs against geometric audit output.
audit=json.loads((ROOT/'evidence/port_audit.json').read_text())
base=audit['base_connectors'];nets=audit['module_signal_net_groups']
assert [p['net'] for p in base['CN8']][1:5]==[nets['3V3'],nets['GND'],nets['GPIO15'],nets['GPIO2']]
assert base['CN3'][3]['net']==nets['GPIO23'] and base['CN4'][3]['net']==nets['GPIO36']
assert len(all_rows)==41 and len({r[0] for _,r in all_rows})==41

W,H=842,595
d=fitz.open()
nav=[]
def wrap(s,width,size):
 lines=[]
 for para in str(s).split('\n'):
  line=''
  for ch in para:
   if line and font.text_length(line+ch,fontsize=size)>width:lines.append(line);line=ch
   else:line+=ch
  lines.append(line)
 return lines
def put(p,x,y,s,size=9,width=780,color=(.12,.16,.21)):
 ls=wrap(s,width,size)
 for i,line in enumerate(ls):p.insert_text((x,y+i*size*1.45),line,fontname='cn',fontsize=size,color=color)
 return y+len(ls)*size*1.45
def page(title,sub):
 p=d.new_page(width=W,height=H);p.insert_font(fontname='cn',fontfile=FONT)
 p.draw_rect(fitz.Rect(30,27,36,51),fill=(.08,.32,.47),color=None)
 put(p,46,46,title,18);put(p,30,72,sub,9.2,color=(.32,.36,.4));nav.append([1,title,len(d)])
 return p
def table(p,y,rows,heads=HEAD,widths=(36,47,188,190,321),size=8.4,minheight=29):
 xs=[30]
 for w in widths:xs.append(xs[-1]+w)
 for i,row in enumerate([heads]+rows):
  ll=[wrap(v,w-12,size) for v,w in zip(row,widths)]
  h=max(minheight,max(map(len,ll))*size*1.45+12)
  assert y+h<562,(row,y,h)
  for j,lines in enumerate(ll):
   rect=fitz.Rect(xs[j],y,xs[j+1],y+h)
   p.draw_rect(rect,fill=(.08,.25,.35) if i==0 else ((.94,.97,.98) if i%2 else (1,1,1)),color=(.8,.84,.86),width=.35)
   put(p,xs[j]+6,y+size+6,'\n'.join(lines),size,widths[j]-12,color=(1,1,1) if i==0 else (.12,.16,.21))
  y+=h
 return y

p=page('OpenBot 520 完整接线表 - 扩展线束','v1.0 | V1C 底板 + CH340G 前板 | 元件面针号 | 软件与 PCB 均未改动')
y=table(p,89,signal)
y=put(p,30,y+20,'T1/T3/T4 待模块电气条件核准。URT-1 的 TXD/RXD 采用飞特面向 MCU 的同名连接约定，仍须核对实物版本。',9.2,color=(.65,.23,.08))
put(p,30,y+6,'现有固件未适配时，T3/T4/U1/U2 不接外设上电运行。可先制作线束并做断电通断核对。',9.2)

p=page('电池分支、稳压与俯仰舵机','动力供电与逻辑 5 V 分开。7.4 V 为暂定输出，不能代替舵机额定参数。')
y=table(p,89,power,size=8.1,minheight=27)
y=put(p,30,y+14,'选用非隔离 DC-DC。输出暂定 7.4 V，须先核对舵机本体允许范围、接口板端口及起动/堵转电流，再确定稳压器与动力线规格。',8.7)
put(p,30,y+4,'P3/P4 保留原电池插头与原底板插座。没有猜测 DC1/DC2 的实物插线用途，必须沿用原厂电池接法并核对正负极。',8.7)

p=page('底板与 CH340G 前板十芯线','F1-F10 按原焊盘号一一对应。L1 为保留全部原连接的逻辑 5 V 分支，逻辑地使用 U3。')
y=table(p,89,front,widths=(36,47,188,190,321),size=8.8,minheight=28)
y=put(p,30,y+20,'L1 从 F9 的 +5V 网络分支，逻辑地回路使用 U3。不能拔掉 F9 后让前板失去原连接。建议使用可插拔十针转接线。',9.2)
y=put(p,30,y+6,'USB-C 口是 CH340G 的 USB 设备口。URT-1 使用本表 MCU UART 连接时不再连接电脑 USB。USB 回供和原板电源选择仍需核对。',9.2)
put(p,30,y+6,'底板 CN5 和前板 CN4 均为十针，但面向插头时会产生镜像。以焊盘号和逐线通断为准，不能仅按线色或排线朝向连接。',9.2)

p=page('两只 520 电机的原六芯线','左轮用底板 CN1 / LF，右轮用底板 CN2 / RF。保留两个后电机接口 CN3 / CN4 用于舵机信号。')
mr=[]
for i in range(6):
 left=motor[i];right=motor[i+6]
 mr.append([str(i+1),left[2],right[2],left[3].replace('左轮 ',''),left[4].replace('GPIO21','左 GPIO21 / 右 GPIO35')])
y=table(p,89,mr,heads=['针号','左轮出发端','右轮出发端','电机端功能','连接说明'],widths=(36,120,120,185,321),size=9.0,minheight=37)
y=put(p,30,y+20,'电机端必须按绕组、编码器 VCC/GND 和相线功能对应。当前没有该批次线束两端的实测序号，因此不把“六针同序”当作已确认。',9.2)
y=put(p,30,y+7,'原板 pin3 的第二相未接主控，每轮仅有一路编码器反馈。本方案不会保留此前双相 A/B 硬件判向，后续软件与里程计需按这一事实适配。',9.2,color=(.65,.23,.08))
put(p,30,y+7,'CN3/CN4 只装 U1、U2、U3 所列触点，其余空置。尤其 pin1/pin6 是 H 桥输出，不接 UART、ToF 或供电地。',9.2)

p=page('关键接口定位 - 按原始 Gerber 顶视坐标','从 PCB 元件面看焊盘。数字为焊盘号，方形代表 pin1。图形不代表插座开口或插头线尾视图。')
# Exact Gerber-relative locations for the three cable connectors.
scale=5.7;ox=53;oy=485
rect=fitz.Rect(ox,oy-65*scale,ox+75*scale,oy)
p.draw_rect(rect,color=(.25,.4,.47),fill=(.96,.98,.98),width=1)
put(p,ox,oy+20,'V1C 元件面定位示意（比例近似）',9)
for ref in ['CN1','CN2','CN3','CN4','CN5','CN8']:
 pads=base[ref]
 for pad in pads:
  x=ox+pad['x_mm']*scale;y=oy-pad['y_mm']*scale
  fill=(.13,.48,.65) if (ref,pad['pin']) in [('CN3',4),('CN3',5),('CN4',4),('CN8',2),('CN8',3),('CN8',4),('CN8',5)] else (.74,.79,.8)
  if pad['pin']==1:p.draw_rect(fitz.Rect(x-2.5,y-2.5,x+2.5,y+2.5),fill=fill,color=None)
  else:p.draw_circle((x,y),2.5,fill=fill,color=None)
  if ref!='CN8':put(p,x+4,y+2.3,str(pad['pin']),6.5,width=20)
  else:put(p,x-2,y+12,str(pad['pin']),6.5,width=20)
 xx=sum(v['x_mm'] for v in pads)/len(pads);yy=sum(v['y_mm'] for v in pads)/len(pads)
 put(p,ox+xx*scale-10,oy-yy*scale-(39 if ref=='CN8' else 45),ref,10,width=60)
put(p,ox+50*scale,oy-35*scale,'DC 插座侧',10,width=100)
legend=[
 'CN8 从图左向右为 6、5、4、3、2、1。',
 'CN8-1 是电机电源，不能接 ToF。',
 'CN8-2/3/4/5 对应 3V3/GND/SDA/SCL。',
 'CN3 从下向上为 1-6，取 4 与 5。',
 'CN4 从上向下为 1-6，只取 4。',
 '原状态灯板需从 CN8 拔下。',
 'ToF 第5-9脚不接主控线。',
 '其默认控制配置必须先确认。',
 '舵机连接 G / V1 / S，DTR 不接。',
 '7.4 V 动力线不接 UART 的 5V 排针。',
 '前板两个三针碰撞口不接 ToF。',
 '所有灯口均不承担舵机动力。',
]
y=119
for item in legend:y=put(p,520,y,item,9.2,width=285)+11

p=page('启用条件与资料范围','电气规划与实际运行分开。完成制作不等于已能运行或已通过硬件验收。')
y=95
for i in [0,2,3,4,5,6,7,9,12,13,14]:
 y=put(p,30,y,notes[i],9.0)+10
assert y<540,y
y=put(p,30,y+5,'公开核对来源（点击打开）',9.1)+4
for name,url in [sources[0],sources[2],sources[3],sources[4]]:
 y=put(p,30,y,name,8.6,color=(.05,.32,.55))
 p.insert_link({'kind':fitz.LINK_URI,'from':fitz.Rect(30,y-13,280,y+1),'uri':url})
assert y<550,y

for i,p in enumerate(d):
 p.draw_line((30,565),(812,565),color=(.78,.82,.84),width=.5)
 put(p,30,581,'OpenBene | 接线规划 v1.0 | 原板不改 | 软件未改 | 电气待确认项见说明',7.6)
 put(p,762,581,f'{i+1} / {len(d)}',7.6,width=50)
d.set_toc(nav)
d.set_metadata({'title':'OpenBot 520 完整接线表 v1.0','author':'OpenBene','subject':'Original PCB wiring plan, no firmware changes'})
d.subset_fonts()
pdf=OUT/'OpenBot_520_完整接线表.pdf'
d.save(pdf,garbage=4,deflate=True)
d.close()
pre=OUT/'preview';pre.mkdir(exist_ok=True)
q=fitz.open(pdf)
for i,p in enumerate(q):p.get_pixmap(matrix=fitz.Matrix(1.5,1.5)).save(pre/f'page_{i+1}.png')
extracted=''.join(p.get_text() for p in q)
assert all(k in extracted for k in ['GPIO23','GPIO36','GPIO15','GPIO2','7.4','TXD','RXD'])
manifest={'version':'1.0','wire_rows':len(all_rows),'pdf_pages':len(q),'source_audit_checks':audit['passed'],'firmware_changed':False,'pcb_changed':False,'pending':['ToF VIN and logic levels/default mode','actual servo voltage and current','URT-1 physical revision and logic supply','connector housing orientation and cable continuity'],'files':{f.name:hashlib.sha256(f.read_bytes()).hexdigest() for f in [pdf,OUT/'OpenBot_520_完整接线表.csv',OUT/'OpenBot_520_完整接线表.md']}}
(OUT/'manifest.json').write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
print(json.dumps({'wire_rows':len(all_rows),'pages':len(q),'output':str(pdf)},ensure_ascii=True))

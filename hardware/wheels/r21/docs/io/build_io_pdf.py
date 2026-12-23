from pathlib import Path
import csv,json,hashlib,xml.etree.ElementTree as ET
import fitz
base=Path(__file__).resolve().parents[2]
out=Path(__file__).resolve().parent
bom=list(csv.reader((base/'bom/BOM_R21.csv').read_text(encoding='utf-8-sig').splitlines()))[1:]
byref={r[0]:r for r in bom}
padnets=dict(v.split('=') for v in byref['U4'][-1].split())
# Physical pad order per ESP32-S3-WROOM-1 datasheet Table 3-1.
pins={4:4,5:5,6:6,7:7,8:15,9:16,10:17,11:18,12:8,13:19,14:20,15:3,16:46,17:9,18:10,19:11,20:12,21:13,22:14,23:21,24:47,25:48,26:45,27:0,28:35,29:36,30:37,31:38,32:39,33:40,34:41,35:42,36:44,37:43,38:2,39:1}
functions={0:('启动按键','SW2 BOOT 按键','启动配置脚；不计入空闲'),1:('UART2 TX','J5 第3针','可改作 GPIO，需修改固件'),2:('UART2 RX','J5 第4针','可改作 GPIO，需修改固件'),4:('电池电压 ADC，当前停用','未引出','R10 DNP；仍接 R11=20k、C14=100nF'),5:('俯仰舵机接收 RX','U10 输出','经接收缓冲器；J9 为共用总线'),6:('俯仰舵机发送 TX','U9 输入','经发送缓冲器；J9 为共用总线'),7:('俯仰舵机发送使能','Q2 栅极','控制半双工方向；高电平使能发送'),8:('左电机 IN1','U6 第3脚','H 桥控制输入'),9:('左电机 IN2','U6 第2脚','H 桥控制输入'),10:('右电机 IN1','U7 第3脚','H 桥控制输入'),11:('右电机 IN2','U7 第2脚','H 桥控制输入'),13:('右轮编码器 A','J8 第3针','编码器电平与线序待实物确认'),14:('右轮编码器 B','J8 第4针','编码器电平与线序待实物确认'),15:('左轮编码器 A','J7 第3针','编码器电平与线序待实物确认'),16:('左轮编码器 B','J7 第4针','编码器电平与线序待实物确认'),19:('原生 USB D-','J4，经串阻/ESD','USB 数据接口占用'),20:('原生 USB D+','J4，经串阻/ESD','USB 数据接口占用'),43:('UART0 TX','J6 第3针','默认启动日志可能输出；兼顾恢复调试'),44:('UART0 RX','J6 第4针','兼顾 UART0 下载与调试')}
straps={3:'与 eFuse 配合选择 JTAG 来源',45:'与 eFuse 配合选择存储器供电电压',46:'与 GPIO0 配合控制启动模式及日志'}
rows=[]
for pad,g in sorted(pins.items(),key=lambda x:x[1]):
 net=padnets[str(pad)]
 if g in (35,36,37):state='内部占用';fn='N8R8 的 Octal PSRAM';connector='不可用于扩展';note='原理图 NC 表示板外不接，非芯片内部空闲'
 elif net=='NC':
  state='空闲 / 特殊' if g in straps else '空闲 / 常规'
  fn='未分配';connector='未引出扩展插座';note=straps.get(g,'新增接口与布线后使用')
 elif g in (1,2,43,44):state='串口已分配';fn,connector,note=functions[g]
 elif g==4:state='预留 / 停用';fn,connector,note=functions[g]
 else:state='板载已占用';fn,connector,note=functions[g]
 rows.append([str(pad),'GPIO'+str(g),net,state,fn,connector,note])
assert len(rows)==36 and sum(r[3].startswith('空闲') for r in rows)==14
assert sum(r[3]=='串口已分配' for r in rows)==4
assert sum(r[3] in ('板载已占用','预留 / 停用') for r in rows)==15
assert {int(r[1][4:]) for r in rows if r[3]=='空闲 / 常规'}=={12,17,18,21,38,39,40,41,42,47,48}
xml=ET.parse(base/'reports/net.xml')
xmlnets={n.get('pin'):('NC' if v.get('name').startswith('unconnected-') else v.get('name')) for v in xml.findall('.//nets/net') for n in v if n.get('ref')=='U4'}
assert xmlnets==padnets
with (out/'Wheels_R21_IO.csv').open('w',newline='',encoding='utf-8-sig') as f:
 w=csv.writer(f);w.writerow(['模组焊盘','GPIO','网络','状态','用途','连接或接口','备注']);w.writerows(rows)
font=fitz.Font(fontfile='C:/Windows/Fonts/msyh.ttc')
d=fitz.open();W,H=841.89,595.28
nav=[]
def wrap(text,width,size):
 lines=[]
 for para in str(text).split('\n'):
  line=''
  for ch in para:
   if font.text_length(line+ch,fontsize=size)>width:
    lines.append(line);line=ch
   else:line+=ch
  lines.append(line)
 return lines
def write(p,x,y,text,size=9.0,color=(.12,.16,.21),width=770):
 lines=wrap(text,width,size)
 for j,l in enumerate(lines):p.insert_text((x,y+j*size*1.4),l,fontname='cn',fontsize=size,color=color)
 return y+len(lines)*size*1.4

def page(title,subtitle):
 p=d.new_page(width=W,height=H);p.insert_font(fontname='cn',fontfile='C:/Windows/Fonts/msyh.ttc')
 p.draw_rect(fitz.Rect(30,25,36,51),fill=(.10,.34,.52),color=None)
 write(p,47,44,title,18)
 write(p,30,70,subtitle,9.1,color=(.3,.35,.4))
 nav.append([1,title,len(d)])
 return p

def table(p,y,headers,data,widths,size=8.4,minrow=23):
 xs=[30]
 for w in widths:xs.append(xs[-1]+w)
 def row(vals,y,head=False):
  ls=[wrap(v,w-10,size) for v,w in zip(vals,widths)]
  height=max(minrow,max(len(v) for v in ls)*size*1.4+10)
  assert y+height<562,(y,height,vals)
  bg=(.10,.27,.4) if head else ((.92,.96,.94) if '空闲 / 常规' in vals else ((1,.96,.87) if '空闲 / 特殊' in vals else (.96,.97,.98)))
  p.draw_rect(fitz.Rect(xs[0],y,xs[-1],y+height),fill=bg,color=(.80,.84,.87),width=.45)
  for x in xs[1:-1]:p.draw_line((x,y),(x,y+height),color=(.80,.84,.87),width=.4)
  for x,ls1 in zip(xs,ls):
   for i,l in enumerate(ls1):p.insert_text((x+5,y+size+5+i*size*1.4),l,fontname='cn',fontsize=size,color=(1,1,1) if head else (.12,.16,.21))
  return y+height
 y=row(headers,y,True)
 for vals in data:y=row(vals,y)
 return y
heads=['焊盘','GPIO','网络','状态','用途','连接或接口','备注 / 限制']
widths=[36,53,91,82,137,124,259]
for part in range(2):
 p=page(f'Wheels R2.1 全部 GPIO 分配表（{part+1}/2）','按 GPIO 编号排序。焊盘号是 U4 模组物理脚号，不能与 GPIO 编号混用。范围为当前 N8R8 模组。')
 write(p,30,91,'36 个 GPIO = 板载占用或预留 15 + 串口已分配 4 + 空闲 14 + PSRAM 内部占用 3。',9.1)
 y=table(p,105,heads,rows[part*18:(part+1)*18],widths)
 write(p,30,y+19,'空闲 14 = 常规 11 + 启动配置 3；加入 4 条串口信号后，潜在扩展共 18。GPIO4 未计入这 18 个。',9,width=782)
p=page('Wheels R2.1 电源、控制引脚及统计口径','补全 U4 的 41 个模组焊盘。以下 5 个为电源、接地或专用控制脚，未计入 GPIO 数量。')
non=[['1','GND','GND','已连接','系统地'],['2','3V3','P3V3','已连接','模组 3.3 V 供电'],['3','EN','EN','已占用','复位使能；接 SW1 RESET 及复位网络'],['40','GND','GND','已连接','系统地'],['41','EPAD','GND','已连接','模组底部接地焊盘']]
y=table(p,94,['焊盘','名称','网络','状态','用途'],non,[50,80,100,110,442],size=10,minrow=25)
notes=[
'本表覆盖 U4 全部 41 个焊盘，其中 36 个对应 GPIO。GPIO22 至 GPIO34 没有本模组的外部焊盘，不可作为本板扩展接口。',
'“15 个常规扩展脚”是 11 个空闲脚加 4 个串口脚的合计。串口脚已有用途，复用时需相应调整固件。UART0 还涉及启动日志、下载与调试。',
'3 个空闲启动配置脚是 GPIO3、GPIO45、GPIO46。上电或复位时会参与配置采样，受 eFuse 设置影响。GPIO0 同样属于启动配置脚，但已接 BOOT 按键，未计入空闲。',
'R10 默认不装，GPIO4 的电池采样停用。该脚仍接 R11 下拉与 C14 滤波，未引出插座，不能按普通空闲脚直接接用。',
'GPIO35、GPIO36、GPIO37 在 N8R8 内部用于 PSRAM。外部原理图标为 NC 并不表示可用。',
'当前 PCB 没有将全部空闲 GPIO 引出。已引出的两组 UART 为 3.3 V TTL。I2C、SPI、PWM 等未来分配需要另行设计，本表未预先承诺这些用途。',
'数据依据为当前 BOM_R21.csv、02_Control.kicad_sch 及导出网表 net.xml。表格已逐脚核对网表连接，未修改电路、PCB 或固件。',
'官方依据为 ESP32-S3-WROOM-1/WROOM-1U 数据手册 v1.8 第 3、4 章。']
y+=24
for n in notes:y=write(p,30,y,n,9.2,width=782)+10
assert y<556,y
url='https://documentation.espressif.com/esp32-s3-wroom-1_wroom-1u_datasheet_en.pdf'
y=write(p,30,y,'乐鑫模组手册（点击打开）',9.2,color=(.05,.32,.6));p.insert_link({'kind':fitz.LINK_URI,'from':fitz.Rect(30,y-14,220,y+2),'uri':url})
p=page('Wheels R2.1 全部外接插座与按键','接口均按 PCB 焊盘号定义。插头朝向和线色不能替代针号，线束仍需与实物核对。')
connector_notes={'J1':'外置整包 BMS 的 4S 电池输入','J2':'触点输入；经 F2 转接 J10；不直接连电池','J3':'短接为 OFF，仅禁用降压，不隔离电池','J4':'原生 USB 数据；整车仍需电池供电','J5':'UART2 DIY；3=GPIO1 TX，4=GPIO2 RX','J6':'UART0 调试；3=GPIO43 TX，4=GPIO44 RX','J7':'左电机；2=3.3V，3=GPIO15，4=GPIO16','J8':'右电机；2=3.3V，3=GPIO13，4=GPIO14','J9':'单俯仰舵机；信号经电平缓冲，非裸 GPIO','J10':'接外部充电保护输入；与主板电池网络断开'}
cons=[]
for i in range(1,11):
 ref='J'+str(i);r=byref[ref];pairs=r[-1].split()
 if ref=='J4':
  defs='GND=A1/A12/B1/B12/SH\nUSB5=A4/A9/B4/B9；CC1=A5；CC2=B5\nD+=A6/B6；D-=A7/B7；NC=A8/B8'
 else:defs='；'.join(pairs)
 cons.append([ref,r[3].split(':')[1],defs,connector_notes[ref]])
cons += [['SW1','RESET 按键','1=EN；2=GND','按下复位主控'],['SW2','BOOT 按键','1=BOOT；2=GND','BOOT=GPIO0；与复位配合进入下载模式']]
y=table(p,94,['位号','封装 / 类型','针脚定义（网络名）','用途 / 备注'],cons,[42,210,315,215],size=8.7,minrow=24)
write(p,30,y+22,'J7/J8 编码器供电和线序、J9 舵机型号及约 7 V 供电仍待确认。J1、J2、J3、J10 均不消耗主控 GPIO。',9.2)
for i,p in enumerate(d):
 write(p,30,H-18,'R2.1 实际连接快照 | 未执行全部 GPIO 引出改板',8,color=(.38,.43,.48))
 p.insert_text((W-85,H-18),f'{i+1} / {len(d)}',fontsize=8,color=(.38,.43,.48))
d.set_toc(nav);d.subset_fonts()
pdf=out/'Wheels_R21_All_IO.pdf';d.save(pdf,garbage=4,deflate=True);d.close()
check=fitz.open(pdf)
assert len(check)==4
text=''.join(p.get_text() for p in check)
for r in rows:assert r[1] in text
for i,p in enumerate(check):
 p.get_pixmap(matrix=fitz.Matrix(1.4,1.4)).save(str(out/f'preview_{i+1}.png'))
(out/'source_manifest.json').write_text(json.dumps({'scope':'R2.1 current wiring, no board changes','gpio_count':36,'free':14,'uart':4,'board_allocated_including_inactive_adc':15,'internal_psram':3,'source_sha256':{str(f.relative_to(base)):hashlib.sha256(f.read_bytes()).hexdigest() for f in [base/'bom/BOM_R21.csv',base/'kicad/02_Control.kicad_sch',base/'reports/net.xml']}},indent=2),encoding='utf8')
print(pdf,len(check),'pages',pdf.stat().st_size,'bytes')

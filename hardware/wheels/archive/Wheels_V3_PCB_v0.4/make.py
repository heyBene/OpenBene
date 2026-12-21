import pcbnew as k,re,shutil
from pathlib import Path
s=Path('../Wheels_V3_110RPM_v0.3')
for n in ['sym-lib-table','WheelsDraft.kicad_sym','Wheels_V3.kicad_pro','520电机核对记录.md','Wheels_V3_IO_v0.1.csv','U1_Header_Reference.csv']:shutil.copy(s/n,n)
b=k.BOARD()
mm=k.FromMM
def xy(x,y):return k.VECTOR2I(mm(90+x),mm(50+y))
def line(x,y,X,Y,l=k.Edge_Cuts):
 t=k.PCB_SHAPE(b);t.SetShape(k.SHAPE_T_SEGMENT);t.SetStart(xy(x,y));t.SetEnd(xy(X,Y));t.SetLayer(l);t.SetWidth(mm(.15));b.Add(t)
def box(x,y,w,h,l):
 for a,c,d,e in [(0,0,w,0),(w,0,w,h),(w,h,0,h),(0,h,0,0)]:line(x+a,y+c,x+d,y+e,l)
def label(x,y,v,l=k.F_SilkS):
 t=k.PCB_TEXT(b);t.SetText(v);t.SetPosition(xy(x,y));t.SetLayer(l);t.SetTextSize(k.VECTOR2I(mm(1),mm(1)));t.SetTextThickness(mm(.16));b.Add(t)
box(0,0,100,100,k.Edge_Cuts)
data={}
def place(r,id,x,y):
 lib,n=id.split(':')
 f=k.FootprintLoad('D:/KiCad/share/kicad/footprints/'+lib+'.pretty',n)
 assert f,id
 f.SetFPID(k.LIB_ID(lib,n));f.SetReference(r);f.Value().SetVisible(False);f.SetPosition(xy(x,y));b.Add(f);data[r]=(id,f)
for i,(x,y) in enumerate([(5,5),(95,5),(5,95),(95,95)]):place('H'+str(i+1),'MountingHole:MountingHole_3.2mm_M3',x,y)
for i,x in enumerate([18,84]):
 place('U'+str(i+2),'Package_SO:TI_SO-PowerPAD-8',x,25)
 for j,(dx,y) in enumerate([(0,34),(-6,34),(6,34)]):
  place('R'+str(i*3+j+1),'Resistor_SMD:R_'+('2512_6332Metric' if not j else '0805_2012Metric'),x+dx,y)
 place('C'+str(i*2+1),'Capacitor_SMD:C_0805_2012Metric',x+7,25)
 place('C'+str(i*2+2),'Capacitor_SMD:CP_Elec_8x10',x-10.5,25)
for i,(x,y,n,title) in enumerate([(12,7,6,'MOTOR L'),(78,7,6,'MOTOR R'),(12,89,4,'UART'),(27,89,2,'SERVO'),(12,47,3,'HALL'),(82,47,3,'RELAY'),(46,89,2,'BAT'),(66,89,2,'SW'),(83,89,2,'DOCK')]):
 if i in [0,1,2,4,5]:id=f'Connector_JST:JST_PH_B{n}B-PH-K_1x0{n}_P2.00mm_Vertical'
 else:id='Connector_PinHeader_2.54mm:PinHeader_1x02_P2.54mm_Vertical'
 place('J'+str(i+1),id,x,y);label(x+n-1 if 'JST' in id else x,y+6,title)
place('U4','Package_SO:SOIC-8_3.9x4.9mm_P1.27mm',47,75)
for i,(x,y) in enumerate([(58,75),(39,73),(39,78),(22,47)]):place('R'+str(i+7),'Resistor_SMD:R_'+('2512_6332Metric' if not i else '0805_2012Metric'),x,y)
for i,(x,y) in enumerate([(49,82),(5,60),(29,60),(71,60),(95,60),(28,47)]):place('C'+str(i+5),'Capacitor_SMD:C_0805_2012Metric',x,y)
for x,t in [(9,'5V TBD'),(75,'SERVO TBD')]:box(x,54,16,23,k.Dwgs_User);label(x+8,65,t,k.Dwgs_User)
box(35,1,30,64,k.Dwgs_User)
label(50,30,'ESP32-S3 / U1',k.Dwgs_User);label(50,60,'USB ACCESS TBD',k.Dwgs_User)
label(50,9,'WHEELS V3');label(50,13,'110 RPM   /   DRAFT')
label(50,104,'PLACEMENT ONLY    /    NO NETS    /    VERIFY ALL FOOTPRINTS',k.Dwgs_User)
for r,x in [('F1',57),('D1',35)]:
 box(x-3,86,6,6,k.Dwgs_User);label(x,89,r,k.Dwgs_User)
for i in range(1,5):data['H'+str(i)][1].SetAttributes(k.FP_BOARD_ONLY|k.FP_EXCLUDE_FROM_BOM|k.FP_EXCLUDE_FROM_POS_FILES)
for file in s.glob('*.kicad_sch'):
 a=file.read_text(encoding='utf8').replace('0.3 PLACEMENT','0.4 PLACEMENT').replace('v0.3','v0.4').replace('NO FOOTPRINTS','TRIAL FOOTPRINTS').replace('全部未分配 PCB 封装','PCB 封装为试排候选').replace('尚未在 KiCad 中打开/运行 ERC；尚未设计 PCB、运行 DRC 或进行实物测试。','PCB 仅供试排，电气设计与实测待完成。')
 chunks=a.split('(symbol (lib_id ')
 for j,c in enumerate(chunks[1:],1):
  r=re.search(r'property "Reference" "(.*?)"',c)[1]
  if r not in data:continue
  id,f=data[r];f.SetValue(re.search(r'property "Value" "(.*?)"',c)[1])
  path=re.search(r'path "/[^/]+/([^"]+)',c)[1]
  f.SetPath(k.KIID_PATH('/'+path+'/'+re.search(r'uuid "([^"]+)',c)[1]))
  chunks[j]=c.replace('property "Footprint" ""','property "Footprint" "'+id+'"')
 Path(file.name).write_text('(symbol (lib_id '.join(chunks),encoding='utf8')
k.SaveBoard('Wheels_V3.kicad_pcb',b)
print(len(data))


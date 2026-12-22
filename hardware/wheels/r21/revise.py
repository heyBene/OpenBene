from pathlib import Path
import pcbnew as p,shutil,csv,re,uuid
old=Path('../r2')
k=Path('kicad')
for d in [k,Path('bom'),Path('reports')]:d.mkdir(exist_ok=True)
for a in (old/'kicad').iterdir():
 if a.name.startswith('~') or a.suffix in ['.kicad_prl','.kicad_pcb']:continue
 f=k/a.name.replace('Wheels_R2','Wheels_R21')
 if a.is_dir():shutil.copytree(a,f,dirs_exist_ok=True);continue
 s=a.read_text(encoding='utf8').replace('Wheels_R2','Wheels_R21').replace('R2 ROUTED','R2.1 ROUTED').replace('100uF 25V','100uF 35V').replace('10uF 35V','10uF 50V').replace('Charging common-port BMS only, 2A fuse provisional.','J2 to J10 only. External charge protection required. R10 DNP (no ADC).')
 if a.name.startswith('01_'):
  s=s.replace('CHARGE / BMS common port','DOCK INPUT').replace('"GND" (shape bidirectional) (at 228.6 87.63','"CHG_RET" (shape bidirectional) (at 228.6 87.63').replace('Common-port 4S BMS','J2 to J10 ONLY - external protection')
  def block(r):
   i=s.rindex('(symbol (lib_id',0,s.index('"Reference" "'+r+'"'))
   j=s.index('\n',s.index('(global_label',s.index('(global_label',i)+1))
   return s[i:j]
  z=block('J2').replace('"J2"','"J10"').replace('DOCK INPUT','EXT PROTECT').replace('"CHG_P"','"CHG_F"').replace('243.84','427.99').replace('233.68','417.83').replace('228.6','412.75')
  z=re.sub(r'uuid "[^"]+"',lambda m:'uuid "'+str(uuid.uuid4())+'"',z)
  s=s.replace(block('D7'),z)
 if a.name.startswith('02_'):
  i=s.index('"Reference" "R10"');j=s.rindex('(dnp no)',0,i)
  s=s[:j]+s[j:].replace('(dnp no)','(dnp yes)',1)
 f.write_text(s,encoding='utf8')
rows=list(csv.reader((old/'bom/BOM_R2.csv').read_text(encoding='utf-8-sig').splitlines()))
b=p.LoadBoard(str(old/'kicad/Wheels_R2.kicad_pcb'))
mm=p.FromMM
def xy(x,y):return p.VECTOR2I(mm(x),mm(y))
draws=b.GetDrawings()
for t in list(b.GetTracks()):
 if t.GetNetname()=='BAT_P' and (t.GetLayerName()=='B.Cu' or isinstance(t,p.PCB_VIA) or t.GetStart().x>mm(120)):b.Delete(t)
 elif t.GetNetname() in ('CHG_F','CHG_P'):b.Delete(t)
for d in draws:
 if hasattr(d,'GetText'):d.SetText(d.GetText().replace('WHEELS R2','WHEELS R2.1').replace('CHG 1+','DOCK 1+'))
 if hasattr(d,'GetText') and d.GetText()=='DOCK 1+':d.SetPosition(xy(122.5,172.5))
b.Delete(b.FindFootprintByReference('D7'))
n=p.NETINFO_ITEM(b,'CHG_RET');b.Add(n)
j=b.FindFootprintByReference('J2')
j.FindPadByNumber('2').SetNet(n)
j.SetValue('DOCK INPUT');j.SetPosition(xy(128,172.5))
h=p.FootprintLoad('D:/KiCad/share/kicad/footprints/Connector_JST.pretty',str(j.GetFPID().GetLibItemName()))
h.SetFPID(j.GetFPID());h.SetReference('J10');h.SetValue('EXT PROTECT')
h.SetPosition(xy(129,163.6));h.SetOrientationDegrees(180)
h.SetPath(p.KIID_PATH(j.GetPath().AsString().rsplit('/',1)[0]+'/'+z.split('uuid "')[1].split('"')[0]))
b.Add(h)
h.Reference().SetVisible(False);h.Value().SetVisible(False)
h.FindPadByNumber('1').SetNet(b.FindNet('CHG_F'));h.FindPadByNumber('2').SetNet(n)
for name,pts in [('CHG_P',[(128,172.5),(129.75,170.75),(129.75,168.625),(134,164.375)]),('CHG_F',[(134,161.625),(132.025,163.6),(129,163.6)]),('CHG_RET',[(126.5,163.6),(126.5,168.5),(128,170)])]:
 for a,c in zip(pts,pts[1:]):
  t=p.PCB_TRACK(b);t.SetStart(xy(*a));t.SetEnd(xy(*c));t.SetLayer(p.F_Cu);t.SetWidth(mm(.8));t.SetNet(b.FindNet(name));b.Add(t)
t=p.PCB_TEXT(b);t.SetText('EXT 1+');t.SetLayer(p.F_SilkS);t.SetTextSize(xy(.82,.82));t.SetTextThickness(mm(.12));t.SetPosition(xy(121,169));b.Add(t)
for r in rows[1:]:
 if r[0]=='J2':r[6]='84.5';r[1]='DOCK INPUT';r[-1]='1=CHG_P 2=CHG_RET'
 if r[0]=='D7':r[:]=['J10','EXT PROTECT','JST B2B-XH-A',rows[2][3],'F','29','75.6','180','1=CHG_F 2=CHG_RET']
 if r[0]=='R10':r[2]='DNP / '+r[2];b.FindFootprintByReference('R10').SetDNP(True)
 if r[1] in ['100uF 25V','10uF 35V']:
  r[1]={'100uF 25V':'100uF 35V','10uF 35V':'10uF 50V'}[r[1]]
  b.FindFootprintByReference(r[0]).SetValue(r[1])
with open('bom/BOM_R21.csv','w',newline='',encoding='utf-8-sig') as f:csv.writer(f).writerows(rows)
p.SaveBoard(str(k/'Wheels_R21.kicad_pcb'),b)




import pcbnew as k,json
from pathlib import Path
mm=k.FromMM
def v(x,y):return k.VECTOR2I(mm(100+x),mm(88+y))
b=k.LoadBoard('Wheels_R2.kicad_pcb')
import re
for name,ref,num in re.findall(r'"(unconnected-\((\w+)-[^"]+-Pad(\w+)\))"',Path('circuit.net').read_text('utf8')):
 n=k.NETINFO_ITEM(b,name);b.Add(n)
 p=b.FindFootprintByReference(ref).FindPadByNumber(num);p.SetNet(n);p.SetPinType('no_connect')
for ref in ['U6','U7']:
 b.FindFootprintByReference(ref).GetField(4).SetText('https://www.ti.com/lit/ds/symlink/drv8870.pdf')
for row in open('routes'):
 n,l,*d=row.split();d=list(map(float,d))
 p=v(d[0]/8,d[1]/8)
 if l=='V':
  t=k.PCB_VIA(b);t.SetPosition(p);t.SetWidth(mm(.62));t.SetDrill(mm(.30));t.SetLayerPair(k.F_Cu,k.B_Cu)
 else:
  t=k.PCB_TRACK(b);t.SetStart(p);t.SetEnd(v(d[2]/8,d[3]/8));t.SetWidth(mm(d[4]));t.SetLayer([k.F_Cu,k.B_Cu][int(l)])
 t.SetNet(b.FindNet(n));b.Add(t)
for lay,n in [(k.In1_Cu,'GND'),(k.In2_Cu,'VBAT'),(k.B_Cu,'GND'),(k.F_Cu,'GND')]:
 z=k.ZONE(b);z.SetNet(b.FindNet(n));z.SetLayer(lay);z.SetLocalClearance(mm(.25));z.SetMinThickness(mm(.2));z.SetPadConnection(k.ZONE_CONNECTION_FULL)
 outline=z.Outline();outline.NewOutline()
 for x,y in [(.5,.5),(65.5,.5),(65.5,87.5),(.5,87.5)]:outline.Append(v(x,y))
 b.Add(z)
for x,y,s in [(7,27.7,'3V3'),(27,30,'12V'),(53,28.3,'7V'),(58,86,'TILT ONLY'),(51,84,'WHEELS R2 / 110 RPM'),(52,4,'UART2  - 3V TX RX'),(52,10,'UART0  - 3V TX RX'),(6,63,'MOTOR L'),(28,63,'MOTOR R'),(18.5,86,'BAT 1+'),(28,87,'CHG 1+'),(37,87,'OFF'),(56,81,'TILT 1=G'),(30,28,'WHEELS R2   /   4S'),(20,23,'RST'),(41,23,'BOOT')]:
 t=k.PCB_TEXT(b);t.SetText(s);t.SetPosition(v(x,y));t.SetLayer(k.F_SilkS);t.SetTextSize(k.VECTOR2I(mm(.82),mm(.82)));t.SetTextThickness(mm(.12));b.Add(t)
p=Path('Wheels_R2.kicad_pro');a=json.loads(p.read_text());a['board']={'design_settings':{'rules':{'min_through_hole_diameter':0.2,'min_clearance':0.2}}};p.write_text(json.dumps(a))
k.ZONE_FILLER(b).Fill(b.Zones())
k.SaveBoard('Wheels_R2.kicad_pcb',b)
a=json.loads(p.read_text());a['board']['design_settings']['rules']['min_through_hole_diameter']=.2;p.write_text(json.dumps(a,indent=2))
print(len(b.GetTracks()))

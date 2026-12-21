import pcbnew as k,json,math,csv
from pathlib import Path
b=k.LoadBoard('Wheels_R2.kicad_pcb')
parts=json.load(open('parts.json',encoding='utf8'))
fs={f.GetReference():f for f in b.GetFootprints()}
mp={}
for refs,item in [('J1','JST B2P-VH'),('J2','JST B2B-XH-A'),('J3 J5 J6','2.54 mm vertical header'),('J7 J8','JST B6B-PH-K'),('J9','JST B3B-XH-A'),('J4','HRO TYPE-C-31-M-12'),('D1','BZT52C12'),('D7','SS54 SMA'),('D5','SMBJ13A'),('D6','SMBJ17A'),('SW1 SW2','E-Switch TL3305A'),('C1 C4 C7','GRM32ER71H106KA12L 50V'),('C2 C5 C8 C33 C34 C35','GRM32ER71E226KE15L'),('C16 C18 C23 C36','Panasonic EEE-FK1V101P 35V'),('R12 R15','2512 0.27 ohm 1% 1W low inductance'),('L1 L2 L3','XGL1060-103MEC')]:
 for r in refs.split():mp[r]=item
with open('BOM_R2.csv','w',encoding='utf-8-sig',newline='') as out:
 w=csv.writer(out);w.writerow(['位号','设计值','选型或采购规格（待核实）','封装','面','X mm','Y mm','角度','网络按脚号'])
 for c in parts:
  r=c['ref'];f=fs[r];v=c['value']
  for num,n in c['nets'].items():
   if n:assert f.FindPadByNumber(num).GetNetname()==n
  w.writerow([r,v,mp.get(r,('X7R '+v if r.startswith('C') else 'thick film 1% '+v if r.startswith('R') and '0.1%' not in v else v.split(' /')[0])),c['fp'],'B' if f.IsFlipped() else 'F',round(k.ToMM(f.GetPosition().x)-100,3),round(k.ToMM(f.GetPosition().y)-88,3),f.GetOrientationDegrees(),' '.join(a+'='+str(n or 'NC') for a,n in c['nets'].items())])
d=json.load(open('netlist_audit.json'));t=list(b.GetTracks());vias=sum(isinstance(i,k.PCB_VIA) for i in t)
d.update(routing='routed; see check.txt',vias=vias,segments=len(t)-vias,footprints=len(fs),layers=b.GetCopperLayerCount(),pad_distance_mm={})
for a,c in [('U6','C15'),('U7','C17'),('U6','R12'),('U7','R15'),('U4','C13'),('U4','C12'),('U1','C3'),('U2','C6'),('U3','C9')]:
 d['pad_distance_mm'][a+'-'+c]=round(min(math.dist(tuple(p.GetPosition()),tuple(q.GetPosition()))/1e6 for p in fs[a].Pads() for q in fs[c].Pads() if p.GetNetname()==q.GetNetname()!='GND'),2)
print(d);Path('netlist_audit.json').write_text(json.dumps(d,indent=2))

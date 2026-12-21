import pcbnew as k,json,math
from pathlib import Path
root=Path(__file__).resolve().parent
parts=json.loads((root/'parts.json').read_text(encoding='utf8'))
b=k.BOARD();mm=k.FromMM
def v(x,y):return k.VECTOR2I(mm(100+x),mm(80+y))
for a,c,d,e in [(0,0,60,0),(60,0,60,80),(60,80,0,80),(0,80,0,0)]:
    s=k.PCB_SHAPE(b);s.SetShape(k.SHAPE_T_SEGMENT);s.SetStart(v(a,c));s.SetEnd(v(d,e));s.SetLayer(k.Edge_Cuts);s.SetWidth(mm(.1));b.Add(s)
b.SetCopperLayerCount(4)
nets={}
for name in sorted({n for c in parts for n in c['nets'].values() if n}):
    n=k.NETINFO_ITEM(b,name);b.Add(n);nets[name]=n
def text(x,y,s,layer=k.F_SilkS):
    t=k.PCB_TEXT(b);t.SetText(s);t.SetPosition(v(x,y));t.SetTextSize(k.VECTOR2I(mm(.8),mm(.8)));t.SetTextThickness(mm(.12));t.SetLayer(layer);b.Add(t)
for c in parts:
    lib,name=c['fp'].split(':')
    f=k.FootprintLoad(str(root/'Wheels.pretty') if lib=='Wheels' else 'D:/KiCad/share/kicad/footprints/'+lib+'.pretty',name)
    if not f:raise RuntimeError(c['fp'])
    f.SetFPID(k.LIB_ID(lib,name));f.SetReference(c['ref']);f.SetValue(c['value']);f.SetPath(k.KIID_PATH(c['path']))
    f.SetPosition(v(c['bx'],c['by']));f.SetOrientationDegrees(c['rot']);f.Value().SetVisible(False);f.Reference().SetVisible(False)
    got=set()
    for p in f.Pads():
        num=p.GetNumber()
        if not num:continue
        assert num in c['nets'],(c['ref'],num)
        if c['nets'][num]:p.SetNet(nets[c['nets'][num]])
        got.add(num)
    assert got==set(c['nets']),(c['ref'],got^set(c['nets']))
    b.Add(f);text(c['bx'],c['by']-2.8,c['ref'],k.F_Fab)
for i,(x,y) in enumerate([(3,15),(57,15),(3,77),(57,77)],1):
    f=k.FootprintLoad(str(root/'Wheels.pretty') if lib=='Wheels' else 'D:/KiCad/share/kicad/footprints/MountingHole.pretty','MountingHole_2.2mm_M2')
    f.SetReference('H'+str(i));f.SetPosition(v(x,y));f.Value().SetVisible(False);f.Reference().SetVisible(False)
    f.SetAttributes(k.FP_BOARD_ONLY|k.FP_EXCLUDE_FROM_BOM|k.FP_EXCLUDE_FROM_POS_FILES);b.Add(f)
fixed={'U4':(30,7,0),'J4':(57.5,25,90),'J7':(5,4,0),'J8':(43,4,0),
       'J5':(5,66,90),'J6':(5,72,90),'J1':(21,76,90),'J2':(30,76,90),'J3':(39,76,90),'J9':(46,76,90)}
fs={f.GetReference():f for f in b.GetFootprints()}
occupied=[]
def bounds(f):
    r=f.GetBoundingBox(False,False)
    return [k.ToMM(r.GetLeft())-100,k.ToMM(r.GetTop())-80,k.ToMM(r.GetRight())-100,k.ToMM(r.GetBottom())-80]
def overlap(a,c,gap=.35):
    return not(a[2]+gap<c[0] or c[2]+gap<a[0] or a[3]+gap<c[1] or c[3]+gap<a[1])
for f in fs.values():
    if f.GetReference().startswith('H'):
        occupied.append((bounds(f),'both'))
for ref,(x,y,rot) in fixed.items():
    f=fs[ref];f.SetPosition(v(x,y));f.SetOrientationDegrees(rot)
    occupied.append((bounds(f),'both' if ref.startswith('J') or ref=='U4' else 'F'))
remaining=[f for r,f in fs.items() if r not in fixed and not r.startswith('H')]
remaining.sort(key=lambda f:-(bounds(f)[2]-bounds(f)[0])*(bounds(f)[3]-bounds(f)[1]))
positions={}
for f in remaining:
    ref=f.GetReference();target=next(c for c in parts if c['ref']==ref)
    choices=[];can_back=ref.startswith(('R','C')) and 'CP_Elec' not in str(f.GetFPID())
    for side in (['F','B'] if can_back else ['F']):
        if side=='B':f.Flip(f.GetPosition(),False)
        f.SetPosition(v(0,0));off=bounds(f)
        tx=target['bx'];ty=target['by']
        options=sorted(((abs(x-tx)+abs(y-ty)+(5 if side=='B' else 0),x,y) for x in range(2,59) for y in range(10,75)),key=lambda p:p[0])
        for score,x,y in options:
            rect=[off[0]+x,off[1]+y,off[2]+x,off[3]+y]
            if rect[0]<.7 or rect[1]<.7 or rect[2]>59.3 or rect[3]>79.3:continue
            if any((s=='both' or side==s) and overlap(rect,r) for r,s in occupied):continue
            choices.append((score,x,y,side,rect));break
        if side=='B':f.Flip(f.GetPosition(),False)
    if not choices:raise RuntimeError('Cannot pack '+ref)
    _,x,y,side,rect=min(choices)
    if side=='B':f.Flip(f.GetPosition(),False)
    f.SetPosition(v(x,y));occupied.append((rect,side));positions[ref]=[x,y,side]
(root/'placement.json').write_text(json.dumps(positions,indent=2))
text(30,19,'WHEELS 2M + 1S',k.Dwgs_User)
text(30,22,'4S PACK / 60 x 80',k.Dwgs_User)
for x,y,s in [(10,7,'MOTOR L'),(43,7,'MOTOR R'),(6,70,'BAT'),(20,70,'CHG'),(30,70,'SW'),(44,74,'SERVO')]:text(x,y,s)
text(30,84,'ENGINEERING DRAFT / UNROUTED / NOT FOR FABRICATION',k.Dwgs_User)
k.SaveBoard(str(root/'Wheels_Integrated.kicad_pcb'),b)
audit={'footprints':len(list(b.GetFootprints())),'nets':len(nets),'tracks':len(list(b.GetTracks())),'board_mm':[60,80],'layers':4,'pad_maps_verified':True}
(root/'board_audit.json').write_text(json.dumps(audit,indent=2))
print(audit)


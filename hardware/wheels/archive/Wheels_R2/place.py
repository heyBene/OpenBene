from pathlib import Path
s=Path('make_board.py').read_text('utf8').split('fixed=')[0].replace('60','66').replace('80','88').replace('(3,15),(57,15),(3,77),(57,77)','(3,4),(63,4),(2.7,85),(63,85)').replace(';text(c[\'bx\'],c[\'by\']-2.8,c[\'ref\'],k.F_Fab)','')
exec(s)
fs={f.GetReference():f for f in b.GetFootprints()}
def put(r,x,y,o=0,back=False):
 f=fs[r];f.SetPosition(v(x,y))
 if back:f.Flip(f.GetPosition(),False)
 f.SetOrientationDegrees(o)
 for item in list(f.GraphicalItems()):
  if item.GetLayer() in (k.F_SilkS,k.B_SilkS) and r in ['U4','J4']:item.SetLayer(k.F_Fab)
for i,x in enumerate([14,35.7,57.4]):
 for r,dx,dy,o in [('U'+str(i+1),0,0,0),('L'+str(i+1),-9,0,180),('C'+str(i*3+1),0,4,0),('C'+str(i*3+2),-10,8.6,0),('C'+str(i+24),0,-2.7,180),('C'+str(i*3+3),-2.3,1,90),('C'+str(i+33),-5,8.6,0),('R'+str(i*2+22),3.25,2.4,90),('R'+str(i*2+23),3.25,-2.4,90)]:
  put(r,x+dx+2,35+dy,o,r in ['C3','C6','C9'])
for i,x in enumerate([9,31]):
 for r,dx,dy,o in [('U'+str(i+6),0,0,0),('R'+str(12+3*i),8.6,-.65,0),('C'+str(15+i*2),5.85,2.95,0),('C'+str(16+i*2),8,9.4,0),('J'+str(i+7),-5,16,0),('R'+str(13+i*3),-5,6,0),('R'+str(14+i*3),-5,8.5,0)]:
  put(r,x+dx,52+dy,o)
pos={
'U4':(33,7),'C12':(21,5,180),'C13':(21,2.8,180),'C11':(21,7.3,180),'R5':(21,14.3,180),'SW1':(26,23),'SW2':(36,23),
'J4':(2.5,19,-90),'U5':(10.6,19,180),'R6':(11,12),'R7':(11,26),'R8':(15,20),'R9':(15,17.7),
'R10':(16,7),'R11':(16,9.5),'C14':(16,12),'J5':(48,7,90),'J6':(48,13,90),
'U8':(56,52),'C19':(49,54),'C20':(63,52),'U9':(53,61),'U10':(60,61),'Q2':(47,60),'R18':(49,56),'R19':(47,64),'R20':(54,65),'R21':(58,65),'C21':(54,57.5),'C22':(61,57.5),'J9':(57,77,90),'C23':(47.9,70.7),
'J1':(8.7,82,0),'J2':(28,83,90),'J3':(36,84,90),'D7':(28,75),'F1':(9,74.5),'F2':(34,75,90),'Q1':(19,76),'D1':(19,71),'R1':(18,84),'C36':(48,23),'D6':(41,77.4),'D5':(17.6,45.6)}
for r,d in pos.items():put(r,*d)
def xy(p):return round(k.ToMM(p.x)-100,4),round(k.ToMM(p.y)-88,4)
with open('pads','w') as out:
 for r,f in fs.items():
  for p in f.Pads():
   a=p.GetBoundingBox()
   print(r,p.GetNumber() or '-',p.GetNetname() or '_',*xy(p.GetPosition()),round(k.ToMM(a.GetWidth()),4),round(k.ToMM(a.GetHeight()),4),2 if p.GetDrillSize().x else int(f.IsFlipped()),file=out)
k.SaveBoard('Wheels_R2.kicad_pcb',b)


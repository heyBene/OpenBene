from pathlib import Path
p=Path('build.py');s=p.read_text('utf8')
g="""
groups=[
 [('01    PACK INPUT   /   Common-port 4S BMS   /   J3 short = shutdown', 'J1 F1 Q1 D1 R1 D6 C36 J3 J2 F2 D7'),
  ('02    LOGIC   /   3.30 V','U1 L1 C1 C3 C24 C2 C33 R22 R23'),
  ('03    TRACTION   /   11.98 V nominal   /   dropout near end of discharge','U2 L2 C4 C6 C25 C5 C34 R24 R25'),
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
 assert seen=={c['ref'] for c in pages[si]['components']}
"""
s=s.replace('for si,s in enumerate(pages):',g+'\nfor si,s in enumerate(pages):').replace("    for c in s['components']:", "    group_layout(si,a)\n    for c in s['components']:").replace('0.5 ELECTRICAL DRAFT','R2 ROUTED REVIEW').replace("a.append(tx(12,12","a.append(tx(20,15").replace("tx(12,22","tx(20,23").replace("x=round((50+i*95)","x=round((50+i*80)")
s='\n'.join(l for l in s.splitlines() if 'kicad_pro' not in l)
p.write_text(s,'utf8')

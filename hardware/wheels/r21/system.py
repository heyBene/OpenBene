from audit import *
import sys,subprocess,numpy as np
assert c['R10'].find("property[@name='dnp']") is not None
p=Path('tests/r21')
def n(ref,pin):
 v=act[ref,str(pin)]
 return '0' if v=='GND' else v
net='R21 integrated functional power model, no external protection module\n'
for ref,ohm in [('F1','.02'),('F2','.05'),('R1','100k'),('R11','20k')]:
 net+='R'+ref+' '+n(ref,1)+' '+n(ref,2)+' '+ohm+'\n'
for ref,val in [('C36','100u'),('C1','10u'),('C4','10u'),('C7','10u')]:
 net+=ref+' '+n(ref,1)+' '+n(ref,2)+' '+val+'\n'
net+=f"""M1 {n('Q1',5)} {n('Q1',4)} {n('Q1',1)} {n('Q1',1)} PGEN L=1u W=1u
Dgate {n('D1',2)} {n('D1',1)} Z12
.model PGEN PMOS (LEVEL=1 VTO=-2 KP=10 RD=.003 RS=.003 IS=1n)
.model Z12 D (IS=1n N=1.5 BV=12 IBV=1m RS=5)
Rpack src {n('J1',1)} .18
Rcontact {n('J2',1)} {n('J2',2)} 10
Rref {n('J10',2)} 0 1G
Rleak {n('J10',1)} 0 1T
Ridle VBAT 0 10k
Vstep k 0 PWL(0 0 1m 0 1.01m 1 3m 1 3.01m 0)
"""
for i,(rail,v,base,delta) in enumerate([('P3V3',3.3,.1,.5),('M12V',12,.3,2.1),('SERVO7',7,.1,1.4)],1):
 u=n('U'+str(i),3)
 assert u=='VBAT' and n('L'+str(i),2)==rail
 net+=f'Bout{i} {rail} 0 V=min({v},max(v({u})-.3,0))\nBload{i} {u} 0 I=v({rail})*({base}+{delta}*v(k))/(.90*max(v({u}),1))\n'
res={}
for v in [16.8,14.8,12.4,-16.8]:
 d=p/('system_'+str(int(v*10))+'.cir')
 d.write_text(net+f'Vpack src 0 {v}\n.save v(vbat) v(p3v3) v(m12v) v(servo7) v(chg_p) v(chg_ret) i(vpack)\n.tran 2u 5m\n.end\n')
 out=d.with_suffix('.npz')
 subprocess.run([sys.executable,'../r2/simulation/scripts/ngrun.py',d,out],check=True,stdout=subprocess.DEVNULL)
 x=np.load(out)
 assert x['time'][-1]>=.004999
 res[v]=dict(bus_min=min(x['vbat']),bus_max=max(x['vbat']),motor_min=min(x['m12v']),peak_A=max(abs(x['vpack#branch'])),dock_max=max(abs(x['chg_p']-x['chg_ret'])))
 assert res[v]['dock_max']<1e-6
 if v<0:assert max(abs(x['vbat']))<.001
 print(v,res[v])
(p/'system.json').write_text(json.dumps(res,indent=2))

from pathlib import Path
import subprocess,sys,numpy as np,csv,json,itertools,hashlib
p=Path(__file__).resolve().parent
old=p.parents[1]/'r2'
rev=sys.argv[1]
b=old if rev=='r2' else p.parent
dest=p/rev
dest.mkdir(exist_ok=True)
rows=list(csv.reader(next((b/'bom').glob('*.csv')).read_text(encoding='utf-8-sig').splitlines()))[1:]
nets={r[0]:r[-1] for r in rows}
if rev=='r2':
 assert nets['D7']=='1=BAT_P 2=CHG_F'
 charge='D7 f pack sch\n.model sch D(IS=10u N=1.3 RS=.025 BV=40 IBV=100u)\nRreturn ret 0 1m'
else:
 assert 'D7' not in nets and nets['J10']=='1=CHG_F 2=CHG_RET' and nets['J2']=='1=CHG_P 2=CHG_RET'
 charge='Ropen f 0 1T\nRref ret 0 1G'
def run(n,s):
 d=dest/(n+'.cir');d.write_text(n+'\n'+s+'\n.end\n')
 out=d.with_suffix('.npz')
 subprocess.run([sys.executable,old/'simulation/scripts/ngrun.py',d,out],check=True,stdout=subprocess.DEVNULL)
 return np.load(out)
x=run('polarity',f'''Vbat pack 0 0
Rport contact ret 10
Rf contact f .05
{charge}
.save v(contact) v(ret) v(pack)
.dc Vbat -16.8 16.8 .1''')
assert len(x['pack'])==337
res={'reversed_port_v':float((x['contact']-x['ret'])[0])}
# Averaged shared input, constant power where regulated, dropout approximation
data=[]
for v,r,eff in itertools.product([16.8,14.8,12.4,11.5],[.1,.3],[.85,.93]):
 for im in [2.4,2*3.465/(.27*.99*9.4)]:
  u=v
  for i in range(60):
   m=min(12,u-.3)
   a=(.6*3.3+1.5*7+im*m)/(eff*u)
   u=v-r*a
  assert abs(u-v+r*a)<1e-6
  data.append([v,r,eff,im,u,m,a])
with (dest/'corners.csv').open('w',newline='') as f:
 w=csv.writer(f);w.writerow('Voc Rtotal efficiency motor_A bus_V motor_V battery_A'.split());w.writerows(data)
res.update(max_pack_A=max(t[-1] for t in data),motor_below_11V4=sum(t[-2]<11.4 for t in data),total=len(data),max_sense_W=(data[1][3]/2)**2*.27*.99,adc_max_V=16.8*20.2/119.2,adc_off_uA=(16.8-.3)/99000*1e6-.3/20200*1e6,servo_release_us_70pct_500pF=-4700*500e-6*np.log(.3),regen_mJ_12_to_13V=.5*.244*25)
# Three simultaneous demand steps on shared bus, no buck switch ripple
x=run('combined','''Vpack src 0 14.8
Rbat src bus .2
Cin bus 0 130u
Vstep k 0 PWL(0 0 1m 0 1.01m 1 3m 1 3.01m 0)
Blogic bus 0 I=3.3*(.1+.5*v(k))/(.9*max(v(bus),1))
Bservo bus 0 I=7*(.1+1.4*v(k))/(.9*max(v(bus),1))
Bmotor bus 0 I=12*(.3+2.1*v(k))/(.9*max(v(bus),1))
.save v(bus) i(vpack)
.tran 1u 5m''')
assert x['time'][-1]>=.004999
res.update(combined_bus_min_V=x['bus'].min(),combined_A=-x['vpack#branch'].min())
if rev!='r2':
 assert 'DNP' in next(r[2] for r in rows if r[0]=='R10')
 res['adc_off_uA']=0
 res['adc_max_V']=0
 assert abs(res['reversed_port_v'])<1e-6
print(res)
(dest/'screen.json').write_text(json.dumps(res,indent=2))

from pathlib import Path
import sys,subprocess,numpy as np
p=Path(__file__).resolve().parent
for n,body in {
'servo_release':'''Vcc supply 0 5
R21 supply sig 4700
Cwire sig 0 500p IC=0
.save v(sig)
.tran 10n 10u uic''',
'braking_open_bound':'''Crail rail 0 244u IC=12
Iregen 0 rail PWL(0 0 1u 1 501u 1 502u 0)
.save v(rail)
.tran 1u 600u uic''',
'charging_path':'''Vcharger pos 0 16.8
Rpath pos f .05
Rreturn ret 0 .05
Rfixture f ret 16.7
.save v(f) v(ret) i(vcharger)
.dc Vcharger 0 16.8 .1''',
'adc_shutdown':'''Vbat bat 0 16.8
R10 bat adc RES
R11 adc 0 20k
Dclamp adc sink diode
.model diode D(Is=1n N=1)
Vclamp sink 0 0
.save i(vclamp)
.dc Vbat 0 16.8 .1'''.replace('RES','100k' if sys.argv[1]=='r2' else '1T')
}.items():
 dest=p/sys.argv[1]; f=dest/(n+'.cir')
 f.write_text(n+'\n'+body+'\n.end\n')
 out=f.with_suffix('.npz')
 subprocess.run([sys.executable,p.parents[1]/'r2/simulation/scripts/ngrun.py',f,out],check=True,stdout=subprocess.DEVNULL)
 x=np.load(out)
 print(n,[(k,x[k][-1]) for k in x.files])
 if 'vclamp#branch' in x and sys.argv[1]!='r2': assert abs(x['vclamp#branch'][-1])<1e-9
 if 'sig' in x: print('t70',np.interp(3.5,x['sig'],x['time']))

from pathlib import Path
p=Path('build.py')
s=Path('../Wheels_Integrated_60x80/build.py').read_text('utf8')
s=s[:s.index("ic('LM2596")]+"ic('TPS54302',[('3','VIN',PI),('1','GND',PI),('5','EN',I)],[('2','SW',O),('4','FB',I),('6','BOOT',P)])\n"+s[s.index('\n',s.index("ic('LM2596")):]
s=s.replace('Wheels_Integrated','Wheels_R2').replace('60x80','66x88').replace('60 x 80','66 x 88').replace('BUCK_OFF','OFF_N').replace('closes to run','closed=OFF').replace("'100k','VBAT','OFF_N'","'100k','OFF_N','GND'").replace("'CHG_P','BAT_P'","'CHG_P','CHG_F'").replace('idx//4)*43','idx//4)*28').replace('y=55+','y=39+')
s=s[:s.index("r(0,'R2'")]+"""
allparts[0]['fp']='Connector_JST:JST_VH_B2P-VH_1x02_P3.96mm_Vertical'
allparts[1]['fp']='Connector_JST:JST_XH_B2B-XH-A_1x02_P2.50mm_Vertical'
two(0,'D','D7','SS54 K=1','BAT_P','CHG_F','Diode_SMD:D_SMA',0,0)
for i,(out,rt) in enumerate(zip(['P3V3','M12V','SERVO7'],['45.3k','191k','107k'])):
    u='U'+str(i+1);sw='SW'+u;fb='FB'+u;bt='BT'+u
    add(0,'TPS54302',u,'TPS54302DDCR',{1:'GND',2:sw,3:'VBAT',4:fb,5:'OFF_N',6:bt},'Package_TO_SOT_SMD:SOT-23-6',0,0)
    two(0,'L','L'+str(i+1),'10uH ETQP5M100YLC','SW'+u,out,'Inductor_SMD:L_Panasonic_PCC-M1040ML',0,0)
    for n,val,a,b,sz in [(1,'10uF 35V','VBAT','GND','1210'),(2,'22uF 25V',out,'GND','1210'),(3,'100nF 50V','VBAT','GND','0603'),(24,'100nF 25V',bt,sw,'0603'),(33,'22uF 25V',out,'GND','1210')]:
        c=cap(0,'C'+str(n+(i*3 if n<4 else i)),val,a,b,0,0)
        c['fp']='Capacitor_SMD:C_'+('1210_3225Metric' if sz=='1210' else '0603_1608Metric')
    r(0,'R'+str(22+i*2),rt+' 0.1%',out,fb,0,0)
    r(0,'R'+str(23+i*2),'10k 0.1%',fb,'GND',0,0)
cap(0,'C36','100uF 35V','VBAT','GND',0,0,True)['fp']='Capacitor_SMD:CP_Elec_8x10'
"""+s[s.index("two(0,'ZENER','D5'"):]
s=s.replace('SMBJ17A','SMBJ17A').replace('6.3x7.7','8x10').replace('220uF 16V','100uF 25V').replace('7.5A / verify I2t','5A 32V').replace("rootid=uid","allparts[[a['ref'] for a in allparts].index('J9')]['fp']='Connector_JST:JST_XH_B3B-XH-A_1x03_P2.50mm_Vertical'\nrootid=uid")
p.write_text(s,encoding='utf8')

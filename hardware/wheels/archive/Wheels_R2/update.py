from pathlib import Path
d=Path('Wheels.pretty')
for lib,name in [('RF_Module','ESP32-S3-WROOM-1'),('Connector_USB','USB_C_Receptacle_HRO_TYPE-C-31-M-12'),('Inductor_SMD','L_Coilcraft_XAL1060-XXX')]:
 s=(Path('D:/KiCad/share/kicad/footprints')/(lib+'.pretty')/(name+'.kicad_mod')).read_text('utf8')
 if lib=='Inductor_SMD':
  s=s.split('\n\t(model ')[0].replace('2.38 9)','2.38 8.5)').replace('XAL1060-XXX','XGL1060-103MEC').replace('8909f858-b441-4d60-acff-8b8ca36f9ede/xal1060','b24aa5e0-05f1-4cd0-a832-a78b6259fe6e/xgl1060')+'\n)'
  name='L_Coilcraft_XGL1060-103MEC'
 else:s=s.replace('F.SilkS','F.Fab')
 (d/(name+'.kicad_mod')).write_text(s,'utf8')
Path('fp-lib-table').write_text('(fp_lib_table (version 7) (lib (name "Wheels")(type "KiCad")(uri "${KIPRJMOD}/Wheels.pretty")(options "")(descr "R2 variants")))')
p=Path('build.py')
s=p.read_text('utf8').replace('Inductor_SMD:L_Panasonic_PCC-M1040ML','Wheels:L_Coilcraft_XGL1060-103MEC').replace('ETQP5M100YLC','XGL1060-103MEC').replace('Connector_USB:','Wheels:').replace('RF_Module:','Wheels:')
p.write_text(s,'utf8')
p=Path('place.py');s=p.read_text('utf-8-sig').replace("k.FootprintLoad('D:/KiCad","k.FootprintLoad(str(root/'Wheels.pretty') if lib=='Wheels' else 'D:/KiCad").replace(',-10,8,0',',-10,8.6,0').replace(',-5,8,0',',-5,8.6,0').replace('24,47','24,48')
p.write_text(s,'utf8')

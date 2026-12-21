import pcbnew as k
from pathlib import Path
d=Path('Wheels.pretty').resolve();d.mkdir(exist_ok=True)
for lib,name in [('RF_Module','ESP32-S3-WROOM-1'),('Connector_USB','USB_C_Receptacle_HRO_TYPE-C-31-M-12')]:
 f=k.FootprintLoad('D:/KiCad/share/kicad/footprints/'+lib+'.pretty',name)
 for item in f.GraphicalItems():
  if item.GetLayer()==k.F_SilkS:item.SetLayer(k.F_Fab)
 f.SetFPID(k.LIB_ID('Wheels',name))
 k.FootprintSave(str(d),f)
Path('fp-lib-table').write_text('(fp_lib_table (version 7) (lib (name "Wheels")(type "KiCad")(uri "${KIPRJMOD}/Wheels.pretty")(options "")(descr "Board edge variants")))')


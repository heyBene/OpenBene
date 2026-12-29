from pathlib import Path
import subprocess
import argparse
import shutil
import urllib.request
import zipfile
root=Path(__file__).resolve().parent
args=argparse.ArgumentParser()
args.add_argument('--arduino-cli', default=shutil.which('arduino-cli') or str(root/'.cache/arduino-cli.exe'))
options=args.parse_args()
commit='a93a9d6796f2a74835a4088f225daec343153c62'
library=root/'.cache'/('VL53L8CX-'+commit)
if not (library/'library.properties').exists():
    library.parent.mkdir(parents=True,exist_ok=True)
    archive=library.parent/'ble-driver.zip'
    urllib.request.urlretrieve('https://codeload.github.com/stm32duino/VL53L8CX/zip/'+commit,archive)
    with zipfile.ZipFile(archive) as source:
        source.extractall(library.parent)
d=root/'.cache/tof_ble'
d.mkdir(parents=True,exist_ok=True)
s=(root/'tof_diagnostic/tof_diagnostic.ino').read_text()
for a,b in [('void setup()', '#include "ble_radio.h"\nvoid setup()'),('delay(1500);','delay(1500); startRadio();'),('void loop() {','void loop() { replyClock();'),('if (!stage("read"', 'uint32_t readyMs=millis(); int16_t mm[64];\n    if (!stage("read"'),('if (good) ++valid;', 'mm[zone]=good?results.distance_mm[target]:-1; if (good) ++valid;'),('Serial.print("STATUS");','sendRanges(frames,readyMs,mm); Serial.print("STATUS");')]:
    assert s.count(a)==1,a
    s=s.replace(a,b)
(d/'tof_ble.ino').write_text(s)
(d/'ble_radio.h').write_bytes((root/'ble_radio.h').read_bytes())
subprocess.run([options.arduino_cli,'compile','--fqbn','esp32:esp32:esp32:PartitionScheme=huge_app','--library',library,'--output-dir',root/'build/ble',d],check=True)

import xml.etree.ElementTree as ET,json,csv,hashlib
from pathlib import Path
x=ET.parse('reports/net.xml')
def read(path):
 rows=list(csv.reader(Path(path).read_text(encoding='utf-8-sig').splitlines()))[1:]
 return {r[0]:r for r in rows}
b=read('bom/BOM_R21.csv')
old=read('../r2/bom/BOM_R2.csv')
nets={n.get('name'):{(a.get('ref'),a.get('pin')) for a in n} for n in x.findall('.//nets/net')}
act={pair:'NC' if k.startswith('unconnected-') else k for k,v in nets.items() for pair in v}
exp={(k,z.split('=')[0]):z.split('=')[1] for k,r in b.items() for z in r[-1].split()}
print('diff',[(k,act.get(k),exp.get(k)) for k in set(act)|set(exp) if act.get(k)!=exp.get(k)][:15])
assert act==exp
assert nets['CHG_RET']=={('J2','2'),('J10','2')} and nets['CHG_F']=={('J10','1'),('F2','2')} and nets['CHG_P']=={('J2','1'),('F2','1')}
assert nets['BAT_P']=={('J1','1'),('F1','1')}
assert {k for k in b if b[k]!=old.get(k)}=={'J2','J10','R10','C1','C4','C7','C16','C18','C23'}
assert set(old)-set(b)=={'D7'}
c={a.get('ref'):a for a in x.findall('.//components/comp')}
assert set(c)==set(b)
for k in c:
 assert c[k].findtext('value')==b[k][1],k
 assert c[k].findtext('footprint')==b[k][3],k
assert 'DNP' in b['R10'][2] and '(attr smd dnp)' in Path('kicad/Wheels_R21.kicad_pcb').read_text()
s=Path('../r2/simulation')
sha=json.loads((s/'results/source_sha256.json').read_text())
for k,v in sha.items():
 if 'kicad' in k and not k.endswith('lck'):assert hashlib.sha256((s/k).read_bytes()).hexdigest()==v,k
print('matched',len(c),len(exp))
Path('reports/audit.json').write_text(json.dumps(dict(components=len(c),pads=len(exp),nets=len(nets),charge_island=True,r2_baseline=True,sha256={str(a):hashlib.sha256(a.read_bytes()).hexdigest() for a in [*Path('kicad').glob('*.kicad_*'),Path('bom/BOM_R21.csv')] if a.suffix not in ('.kicad_prl','.lck')}),indent=2))


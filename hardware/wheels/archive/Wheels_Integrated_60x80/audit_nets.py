from pathlib import Path
import re,json
p=Path(__file__).resolve().parent
def parse(file):
    tokens=re.findall(r'"(?:\\.|[^"\\])*"|[()]|[^\s()]+',file.read_text(encoding='utf8'))
    stack=[];root=[]
    for t in tokens:
        if t=='(':
            n=[];(stack[-1] if stack else root).append(n);stack.append(n)
        elif t==')':stack.pop()
        else:stack[-1].append(json.loads(t) if t.startswith('"') else t)
    assert not stack and len(root)==1
    return root[0]
def child(n,key):return next(x for x in n if isinstance(x,list) and x and x[0]==key)
def children(n,key):return [x for x in n if isinstance(x,list) and x and x[0]==key]
tree=parse(p/'circuit.net')
actual={}
for net in children(child(tree,'nets'),'net'):
    name=child(net,'name')[1]
    if name.startswith('unconnected-'):continue
    for node in children(net,'node'):
        ref=child(node,'ref')[1];pin=child(node,'pin')[1]
        if not ref.startswith('#'):actual[(ref,pin)]=name
parts=json.loads((p/'parts.json').read_text(encoding='utf8'))
expected={(c['ref'],pin):name for c in parts for pin,name in c['nets'].items() if name}
assert expected==actual,{'missing':list(expected.keys()-actual.keys()),'extra':list(actual.keys()-expected.keys()),'wrong':[(k,expected[k],actual[k]) for k in expected.keys()&actual.keys() if expected[k]!=actual[k]][:8]}
report={'components':len(parts),'connected_symbol_pins_verified':len(actual),'network_count':len(set(actual.values())),'exported_kicad_netlist_matches_design':True,'pcb_pad_map_verified_by_make_board':True,'routing':'NOT COMPLETED','hardware':'NOT TESTED'}
(p/'netlist_audit.json').write_text(json.dumps(report,indent=2))
print(report)

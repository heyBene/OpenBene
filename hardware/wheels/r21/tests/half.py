import numpy as np,json
from pathlib import Path
x=np.load('half.npz')
t=x['time']; v=x['out']
assert t[-1]>=.001499 and np.isfinite(v).all()
a=v[t>=.0004]
r={'min_after_400us':min(a),'max_after_400us':max(a),'last_s':t[-1],'samples':len(t)}
print(r)
Path('half.json').write_text(json.dumps(r,indent=2))

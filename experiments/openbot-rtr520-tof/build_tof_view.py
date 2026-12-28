"""Build a self-contained replay of real diagnostic frames, not synthetic data."""
from pathlib import Path
import json
import statistics

root = Path(__file__).resolve().parent
sources = ['20261228_tof_after_voltage_check.log', '20261228_tof_stability_60s.log']
frames = []
sessions = []
for name in sources:
    path = root / 'logs' / name
    current = None
    found = []
    errors = []
    for line in path.read_text(encoding='utf-8', errors='replace').splitlines():
        parts = line.split(',')
        if parts[0] == 'FAIL': errors.append(line)
        if parts[0] == 'FRAME':
            current = {'n':int(parts[1]), 'ms':int(parts[2]), 'rows':{}, 'source':name}
        elif parts[0] == 'MM' and current:
            row = int(parts[1]); values = [int(x) for x in parts[2:]]
            if len(values) == 8 and 0 <= row < 8: current['rows'][row] = values
        elif parts[0] == 'VALID' and current and len(current['rows']) == 8:
            current['mm'] = sum([current['rows'][i] for i in range(8)], [])
            current['valid'] = int(parts[1]); del current['rows']
            assert sum(v >= 0 for v in current['mm']) == current['valid']
            found.append(current); current = None
    frames.extend(found)
    gaps = [b['ms']-a['ms'] for a,b in zip(found,found[1:])]
    sessions.append({'file':name, 'complete_frames':len(found), 'errors':errors,
        'first_ms':found[0]['ms'] if found else None,
        'last_ms':found[-1]['ms'] if found else None,
        'fps':round(1000/statistics.mean(gaps),3) if gaps else None,
        'maximum_gap_ms':max(gaps) if gaps else None,
        'median_valid_zones':statistics.median(f['valid'] for f in found) if found else None})
assert frames
report = {'units':'mm', 'orientation':'sensor native order, installation not calibrated',
          'invalid':-1, 'strict_valid_status':5, 'sessions':sessions}
out = root/'reports'; out.mkdir(exist_ok=True)
(out/'tof_measurement_summary.json').write_text(json.dumps(report,indent=2),encoding='utf-8')
template = r'''<!doctype html><html lang="zh-CN"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<style>
:root{color-scheme:light dark;font-family:var(--font-sans,system-ui);color:var(--foreground,#22313b)}
body{margin:0}p{line-height:1.6;margin:0 0 12px}button,select{font:inherit;padding:8px 12px;border:1px solid var(--border,#b8c2ca);border-radius:var(--radius,8px);background:var(--secondary,#eef2f4);color:var(--foreground,#22313b)}
.controls{display:flex;gap:8px;align-items:center;flex-wrap:wrap;margin:12px 0}.muted{color:var(--muted-foreground,#667581);font-size:13px}
.board{max-width:560px;margin:auto}.grid{display:grid;grid-template-columns:repeat(8,minmax(0,1fr));gap:4px}
.cell{aspect-ratio:1.15;display:flex;align-items:center;justify-content:center;border-radius:5px;background:var(--muted,#dfe5eb);font:600 clamp(11px,3vw,18px) var(--font-mono,monospace);border:1px solid var(--border,#bac8d2)}
.cell span{background:var(--card,#fff);color:var(--foreground,#172c3d);border-radius:3px;padding:2px 3px;opacity:.94}
.cell.invalid{background:var(--muted,#dfe5eb);color:var(--muted-foreground,#667581)}
.legend{display:flex;justify-content:space-between;gap:8px;font-size:12px;margin:9px 0}.gradient{height:10px;border-radius:6px;background:linear-gradient(to right,var(--chart-1,#2385c4),var(--chart-2,#d68d39));margin-top:12px}
input[type=range]{width:100%;accent-color:var(--primary,#237ac1);margin:14px 0}.stats{display:flex;gap:16px;flex-wrap:wrap;margin:12px 0;font-size:14px}
</style></head><body>
<p><strong>VL53L8CX · 8×8 实测回放</strong><br><span class="muted">串口记录，非实时画面。数值单位 mm；灰格为无有效测距。画面沿用传感器原始区域顺序，尚未校准安装方向。</span></p>
<div class="controls"><button id="play">播放</button><button id="first">回到开头</button><label>色阶上限 <select id="range"><option value="500">500 mm</option><option value="1000">1000 mm</option><option value="4000" selected>4000 mm</option></select></label></div>
<div class="board"><div class="grid" id="grid" role="img" aria-label="64区域距离热力图"></div><div class="gradient"></div><div class="legend"><span>近：0 mm</span><span id="scale">远：4000 mm</span></div></div>
<input id="seek" type="range" min="0" max="__MAX__" value="0" aria-label="拖动选择记录帧">
<div class="stats"><span id="counter"></span><span id="valid"></span><span id="median"></span></div>
<p class="muted" id="source"></p><p class="muted">可以将手掌或平整纸板移入视野，比较不同记录帧中的区域变化。读数变化仅证明响应，实际精度需要用已知距离的目标另行验证。</p>
<script>
const frames=__FRAMES__;
const $=id=>document.getElementById(id), cells=[];
for(let i=0;i<64;i++){const d=document.createElement('div');d.className='cell';d.appendChild(document.createElement('span'));$('grid').appendChild(d);cells.push(d);}
let index=0,timer=null;
function draw(){const f=frames[index],limit=Number($('range').value),good=f.mm.filter(x=>x>=0).sort((a,b)=>a-b);
cells.forEach((cell,i)=>{const v=f.mm[i];cell.className='cell'+(v<0?' invalid':'');cell.firstChild.textContent=v<0?'—':v;
cell.style.background=v<0?'':`color-mix(in srgb,var(--chart-1,#2385c4) ${100*(1-Math.min(v/limit,1))}%,var(--chart-2,#d68d39))`;
cell.title=`行 ${Math.floor(i/8)}，列 ${i%8}：${v<0?'无有效值':v+' mm'}`;});
$('seek').value=index;$('counter').textContent=`记录 ${index+1}/${frames.length} · 设备帧 ${f.n}`;
$('valid').textContent=`有效 ${f.valid}/64`;$('median').textContent=good.length?`区域中位数 ${good.length%2?good[(good.length-1)/2]:(good[good.length/2-1]+good[good.length/2])/2} mm`:'无有效区域';
$('source').textContent=`来源 ${f.source} · 设备运行 ${(f.ms/1000).toFixed(2)} 秒`;$('scale').textContent=`远：${limit} mm（超出则饱和）`;}
function pause(){clearTimeout(timer);timer=null;$('play').textContent='播放';}
function tick(){if(index>=frames.length-1){pause();return;}const delta=Math.max(50,Math.min(1000,frames[index+1].ms-frames[index].ms));timer=setTimeout(()=>{index++;draw();tick();},delta);}
$('play').onclick=()=>{if(timer){pause();return;}if(index===frames.length-1)index=0;$('play').textContent='暂停';draw();tick();};
$('first').onclick=()=>{pause();index=0;draw();};$('seek').oninput=e=>{pause();index=Number(e.target.value);draw();};$('range').onchange=draw;
index=Math.min(frames.length-1,60);draw();
</script></body></html>'''
html=template.replace('__MAX__',str(len(frames)-1)).replace('__FRAMES__',json.dumps(frames,separators=(',',':')))
path=out/'ToF_8x8_实测回放.html';path.write_text(html,encoding='utf-8')
print(json.dumps(report,indent=2));print(path)

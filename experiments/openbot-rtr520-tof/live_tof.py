"""Live USB ToF heatmap. No server; reads the diagnostic firmware at 115200."""
from pathlib import Path
import argparse
from collections import deque
import json
import queue
import statistics
import threading
import time
import sys
import traceback
import tkinter as tk
from tkinter import ttk
import serial

ROOT = Path(__file__).resolve().parent

class FrameParser:
    def __init__(self): self.current = None
    def feed(self, line):
        p = line.strip().split(',')
        try:
            if p[0] == 'FRAME':
                self.current = {'frame':int(p[1]), 'device_ms':int(p[2]), 'rows':{}}
            elif p[0] == 'MM' and self.current:
                row = int(p[1]); values = list(map(int,p[2:]))
                if 0 <= row < 8 and len(values) == 8: self.current['rows'][row] = values
            elif p[0] == 'VALID' and self.current and len(self.current['rows']) == 8:
                f = self.current; self.current = None
                f['mm'] = sum([f['rows'][r] for r in range(8)],[]); del f['rows']
                f['valid'] = int(p[1])
                if sum(v >= 0 for v in f['mm']) != f['valid']: return None
                return f
        except (ValueError,IndexError,KeyError): self.current = None
        return None

def color(mm, maximum):
    if mm < 0: return '#303b49'
    stops = [(37,99,235),(6,182,212),(34,197,94),(250,204,21),(239,68,68)]
    x = min(1,max(0,mm/maximum))*4
    i = min(3,int(x)); k = x-i
    rgb = [round(a*(1-k)+b*k) for a,b in zip(stops[i],stops[i+1])]
    return '#%02x%02x%02x'%tuple(rgb)

class App:
    def __init__(self, root, port):
        self.root=root; self.port=port; self.q=queue.Queue(maxsize=64)
        self.stop=threading.Event(); self.thread=None; self.latest=None; self.received=0
        self.arrivals=deque(maxlen=30); self.last=0; self.frozen=False
        self.path=ROOT/'logs'/time.strftime('live_%Y%m%d_%H%M%S.log')
        root.title('OpenBene · ToF 实时热力图'); root.geometry('760x820'); root.minsize(600,700)
        root.configure(bg='#101824')
        tk.Label(root,text='VL53L8CX  ·  8×8 实时测距',font=('Microsoft YaHei UI',19,'bold'),bg='#101824',fg='#eef5ff').pack(pady=(16,5))
        tk.Label(root,text=f'{port} / 115200  ·  单位 mm  ·  灰格 = 无有效值',font=('Microsoft YaHei UI',10),bg='#101824',fg='#a6bbd1').pack()
        bar=ttk.Frame(root); bar.pack(fill='x',padx=22,pady=12)
        self.freeze=ttk.Button(bar,text='暂停画面',command=self.toggle); self.freeze.pack(side='left',padx=3)
        ttk.Button(bar,text='重新连接',command=self.reconnect).pack(side='left',padx=3)
        tk.Label(bar,text='色阶上限').pack(side='left',padx=(20,3))
        self.scale=tk.StringVar(value='4000')
        menu=ttk.Combobox(bar,textvariable=self.scale,values=['500','1000','2000','4000'],width=7,state='readonly')
        menu.pack(side='left'); menu.bind('<<ComboboxSelected>>',lambda e:self.draw())
        tk.Label(bar,text='mm').pack(side='left',padx=3)
        self.canvas=tk.Canvas(root,bg='#101824',highlightthickness=0,height=500)
        self.canvas.pack(fill='both',expand=True,padx=22); self.canvas.bind('<Configure>',lambda e:self.draw())
        self.legend=tk.Label(root,text='',bg='#101824',fg='#bdd0e2',font=('Microsoft YaHei UI',10));self.legend.pack(pady=5)
        self.stats=tk.Label(root,text='等待串口数据…',bg='#101824',fg='#eef5ff',font=('Microsoft YaHei UI',12));self.stats.pack(pady=6)
        self.state=tk.Label(root,text='',bg='#101824',fg='#96caad',wraplength=710,font=('Microsoft YaHei UI',10));self.state.pack(padx=20,pady=5)
        tk.Label(root,text='颜色：蓝 → 青 → 绿 → 黄 → 红，表示由近到远\n传感器原始区域顺序，尚未校准安装方向；暂停画面时仍采集日志。',bg='#101824',fg='#8da3b9',font=('Microsoft YaHei UI',10)).pack(pady=(4,14))
        root.protocol('WM_DELETE_WINDOW',self.close)
        self.connect(); self.poll()

    def send(self, kind, value):
        try: self.q.put_nowait((kind,value))
        except queue.Full: pass

    def reader(self):
        s=None
        try:
            self.path.parent.mkdir(exist_ok=True)
            s=serial.Serial(port=None,baudrate=115200,timeout=.3)
            s.dtr=False;s.rts=False;s.port=self.port;s.open()
            self.send('state','USB 已连接，等待完整测距帧')
            parser=FrameParser()
            with self.path.open('ab') as log:
                while not self.stop.is_set():
                    b=s.readline()
                    if not b: continue
                    log.write(b)
                    line=b.decode('utf-8',errors='replace').strip()
                    if line.startswith(('FAIL,','HALTED,','OPENBENE_TOF_')): self.send('state',line)
                    f=parser.feed(line)
                    if f: log.flush();self.send('frame',f)
        except Exception as e: self.send('state',f'串口已断开 / 打开失败：{e}')
        finally:
            if s: s.close()

    def connect(self):
        self.stop.clear(); self.thread=threading.Thread(target=self.reader,daemon=True);self.thread.start()

    def reconnect(self):
        self.stop.set()
        if self.thread: self.thread.join(timeout=1)
        if self.thread and self.thread.is_alive(): return
        self.arrivals.clear();self.last=0;self.latest=None;self.draw();self.connect()

    def toggle(self):
        self.frozen=not self.frozen;self.freeze.configure(text='恢复实时画面' if self.frozen else '暂停画面')
        if not self.frozen:self.draw()

    def poll(self):
        for _ in range(64):
            try:kind,value=self.q.get_nowait()
            except queue.Empty:break
            if kind=='state':self.state.configure(text=value)
            else:
                self.latest=value;self.received+=1;self.last=time.monotonic();self.arrivals.append(self.last)
                good=[x for x in value['mm'] if x>=0]
                fps=(len(self.arrivals)-1)/(self.arrivals[-1]-self.arrivals[0]) if len(self.arrivals)>1 else 0
                self.stats.configure(text=f"帧 {value['frame']}   |   {fps:.1f} fps   |   有效 {value['valid']}/64   |   中位数 {statistics.median(good) if good else '—'} mm")
                self.state.configure(text='实时接收中' if not self.frozen else '画面已暂停，仍在采集')
                if not self.frozen:self.draw()
                status={**value,'received_frames':self.received,'host_time':time.strftime('%Y-%m-%d %H:%M:%S'),'fps':round(fps,2),'paused':self.frozen,'log_file':str(self.path)}
                try:
                    (ROOT/'logs/live_status.json').write_text(json.dumps(status,ensure_ascii=False),encoding='utf-8')
                except OSError:
                    pass  # A concurrent log reader must not stop the GUI update loop.
        if self.last and time.monotonic()-self.last>2:
            self.state.configure(text='超过 2 秒未收到新帧，当前画面已过期；请检查 USB / 模块')
        self.root.after(50,self.poll)

    def draw(self):
        c=self.canvas;c.delete('all');w=c.winfo_width();h=c.winfo_height()
        size=min(w-24,h-10);step=size/8;x0=(w-size)/2;y0=5;maximum=int(self.scale.get())
        values=self.latest['mm'] if self.latest else [-1]*64
        for i,v in enumerate(values):
            x=x0+(i%8)*step;y=y0+(i//8)*step
            c.create_rectangle(x+2,y+2,x+step-2,y+step-2,fill=color(v,maximum),outline='')
            text='—' if v<0 else str(v)
            tx=x+step/2;ty=y+step/2
            c.create_text(tx+1,ty+1,text=text,fill='#101824',font=('Consolas',max(10,int(step*.22)),'bold'))
            c.create_text(tx,ty,text=text,fill='#ffffff',font=('Consolas',max(10,int(step*.22)),'bold'))
        self.legend.configure(text=f'蓝：0 mm       红：{maximum} mm（超出上限颜色饱和，数值保留）')

    def close(self):
        self.stop.set()
        if self.thread:self.thread.join(timeout=1)
        self.root.destroy()

if __name__=='__main__':
    (ROOT/'logs').mkdir(exist_ok=True)
    sys.stderr=(ROOT/'logs/live_gui_errors.log').open('a',encoding='utf-8',buffering=1)
    parser=argparse.ArgumentParser();parser.add_argument('--port',default='COM11');args=parser.parse_args()
    window=tk.Tk()
    window.report_callback_exception=lambda *err:traceback.print_exception(*err,file=sys.stderr)
    app=App(window,args.port)
    window.geometry(f'760x{min(820,window.winfo_screenheight()-90)}+30+30')
    window.after(300,lambda:(window.deiconify(),window.lift()))
    window.mainloop()

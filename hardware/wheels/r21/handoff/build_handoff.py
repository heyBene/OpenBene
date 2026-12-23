from pathlib import Path
import fitz, zipfile, hashlib, json, datetime, subprocess
base=Path('hardware/wheels/r21')
out=base/'handoff';out.mkdir(exist_ok=True)
font='C:/Windows/Fonts/msyh.ttc'
doc=fitz.open()
texts=[('Wheels R2.1 硬件审核交接', '''本资料用于硬件工程师审查现有电路与 PCB。当前版本为评审样板，尚未完成实物测试或生产放行。原 R2 及仿真历史保留在随附历史资料包中。

设计目标为两只 12 V、110 RPM 的 520 减速电机和一只原飞特俯仰总线舵机。主控为 ESP32-S3-WROOM-1-N8R8。电池按外置整包 BMS 的 4S 锂电池设计，输入上限按 16.8 V 假设。PCB 为 66 × 88 mm 四层板。

本 PDF 随后附上 5 页原理图和 1 页 PCB 正面图。原理图采用器件排列加全局网络标签表达连接，保留可放大的矢量内容。同名全局标签跨页相连。它尚未整理成常规功能电路连线图，阅读电流路径需同时追踪标签，工程师可结合 KiCad 高亮网络审查。

请以随附 KiCad 工程和 BOM 为审核依据，逐项核对芯片物理引脚、封装和采购规格。自定义符号与封装库已随工程提供，需独立核实。已配置的 ERC、DRC、未连接检查和原理图与 PCB 一致性检查均为零项问题。报告列出了忽略项，这些结果不能代替电路正确性和实物验证。

本交接包记录当前 R2.1，未改为近期讨论的简化充电版本。请先评估下页列出的功能缺口，再决定是否继续使用本版或修改电路。

工程入口为 kicad/Wheels_R21.kicad_pro。PDF 可用于阅读和批注，源文件可用于网络核查和修改。BOM、审核说明、I/O 分配表、规则检查及历史仿真资料一并提供。'''),('Wheels R2.1 待审核事项', '''1. 充电连接。J2 经 F2 转接 J10，充电正负线均与电池输入及主板地断开。只连接电池和充电触点无法充电。J10 需要外接经过验证的充电保护电路。该改动由 AI 设计时引入，尚不满足用户希望单板简单连接充电贴片的目标。请确定匹配充电器、4S 整包 BMS 和触点保护后，重新审核接线。F2 暂选 2 A，不能承担恒流恒压充电管理。

2. 电池采样。R10 默认不装，用于消除关机时向主控采样引脚送电的路径。当前没有可用的电池电压采样，低电量控制未实现。若恢复采样，需审查掉电引脚注入和采样开关方案。

3. 电机与舵机。电机额定转速已确定为 110 RPM，编码器允许供电电压、线束顺序、实际堵转电流与启动负载未确认。DRV8870 每轮名义限流约 1.22 A。原飞特舵机具体型号、波特率、协议及允许电压未确认，约 7 V 供电仍为候选值。

4. 供电余量。三路同时加载的平均模型中，12.4 V 电池输入对应电机电源最低约 11.28 V。该模型假设 90% 转换效率和 0.3 V 降压压差，未包含真实启动、开关纹波或热效应。需决定允许低电量降速，或更换电机供电架构。

5. 审核重点。核对充电和反接故障路径、主电源与电机回流、降压环路布局、陶瓷电容有效容量、限流与热设计、急停回馈钳位、USB 与 UART、电机编码器电平、射频天线空间、封装和装配工艺。先确认模型与实物参数，再制定限流台架和整机测试方案。

请在批注中记录问题位号、网络、依据、建议改法及复测方法。现有仿真仅为部分电路和简化整板分析，未验证温升、EMC、寿命、真实通信或整机可靠性。''')]
for title,body in texts:
 p=doc.new_page(width=595.28,height=841.89)
 p.insert_font(fontname='cn',fontfile=font)
 p.draw_rect(fitz.Rect(40,32,47,65),color=None,fill=(.08,.32,.52))
 p.insert_text((58,56),title,fontname='cn',fontsize=18,color=(.08,.22,.34))
 rem=p.insert_textbox(fitz.Rect(45,88,550,770),body,fontname='cn',fontsize=10.7,lineheight=1.5,color=(.12,.15,.18))
 assert rem>=0,rem
src=fitz.open(base/'reports/schematic.pdf');doc.insert_pdf(src)
src=fitz.open(base/'reports/front.pdf')
rects=[a['rect'] for a in src[0].get_drawings()]
bounds=fitz.Rect(rects[0])
for r in rects[1:]:bounds|=r
bounds=fitz.Rect(bounds.x0-4,bounds.y0-4,bounds.x1+4,bounds.y1+4)
p=doc.new_page(width=595.28,height=841.89)
p.insert_font(fontname='cn',fontfile=font)
p.insert_text((45,50),'Wheels R2.1 PCB 正面评审图',fontname='cn',fontsize=18,color=(.08,.22,.34))
p.show_pdf_page(fitz.Rect(45,85,550,770),src,0,clip=bounds)

for i,p in enumerate(doc):
 p.insert_text((p.rect.width-185,p.rect.height-12),f'Review draft | {i+1}/{len(doc)}',fontsize=8,color=(.4,.4,.4))
doc.subset_fonts()
pdf=out/'Wheels_R21_Engineer_Review.pdf';doc.save(pdf,garbage=4,deflate=True);doc.close()
d=fitz.open(pdf)
assert len(d)==8 and '待审核事项' in d[1].get_text()
for i in [0,1,7]:d[i].get_pixmap(matrix=fitz.Matrix(1.2,1.2)).save(str(out/'preview'/f'review_{i+1}.png'))
readme='''Wheels R2.1 硬件工程师审核包

先阅读 Wheels_R21_Engineer_Review.pdf。它包含审核说明、已知问题、5 页矢量原理图和 PCB 正面图。

kicad 为可编辑源工程及本地符号、封装库，bom 为采购清单，reports 为检查证据。R21_Review_Notes.md 为现有验证记录。docs/io 为全部 GPIO 和插座分配的 PDF、CSV 及数据依据。历史仿真包保留测试脚本和模型。

本版充电线通过 J2、F2、J10 独立转接，需要外部充电电路。R10 默认不装，电池电压采样不可用。原理图使用全局网络标签排列，尚未整理成常规功能连线图。未经实物测试，未放行生产。
'''
(out/'交接说明.txt').write_text(readme,encoding='utf-8-sig')
files={pdf:pdf.name,out/'交接说明.txt':'交接说明.txt',base/'README.md':'R21_Review_Notes.md'}
for sub in ['kicad','bom','reports']:
 for f in (base/sub).rglob('*'):
  if f.is_file() and not f.name.startswith('~') and f.suffix not in ['.kicad_prl','.lck'] and 'initial' not in f.parts:
   files[f]=f.relative_to(base).as_posix()
files[base.parent/'releases/Wheels_R21_Review.zip']='history_and_simulation/Wheels_R21_Review.zip'
for f in (base/'docs/io').iterdir():
 if f.is_file() and f.suffix in ('.pdf','.csv','.json','.py'):files[f]=f.relative_to(base).as_posix()
# Keep the reviewed project settings in the package. The local GUI may add defaults.
project_path='kicad/Wheels_R21.kicad_pro'
reviewed_project=subprocess.check_output(['git','show','HEAD:hardware/wheels/r21/'+project_path])
payloads={n:(reviewed_project if n==project_path else f.read_bytes()) for f,n in files.items()}
manifest={n:hashlib.sha256(content).hexdigest() for n,content in payloads.items()}
zpath=out/'Wheels_R21_Engineer_Handoff.zip'
with zipfile.ZipFile(zpath,'w',zipfile.ZIP_DEFLATED) as z:
 for n,content in payloads.items():z.writestr(n,content)
 z.writestr('SHA256.json',json.dumps(manifest,indent=2,ensure_ascii=False))
with zipfile.ZipFile(zpath) as z:
 assert z.testzip() is None
 assert all(hashlib.sha256(z.read(n)).hexdigest()==h for n,h in manifest.items())
print('PDF pages',len(d),'ZIP files',len(files),'ZIP bytes',zpath.stat().st_size)

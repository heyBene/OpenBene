# 11 3DGS 场景扫描（3DGS Scan）详细设计

> 当前最小实现与环境阻塞见 [README.md](README.md)。下文为完整设计，不能视为已完成训练或导出。
>
> 状态：设计稿 · 目标平台：Android 采集 + Windows/NVIDIA PC 训练 + 浏览器查看 · 预计：现有数据跑通 1–2 天，手机采集到成片 5–8 天
> 复用：09 PhotoBot 的清晰度筛选与多视角采集思路、05 Zenoh 的数据回传、现有 `openbene_local/artifacts/.venv-nerfstudio`

## 1. 一句话与展示目标

小车绕着一个物体或房间角落慢慢拍一圈，把手机视频送到电脑，用现成的 3D Gaussian Splatting 管线重建出可以在浏览器里旋转、缩放、走近查看的 3D 场景。

展示视频要证明三件事：

1. 输入只是普通手机拍摄，不需要专业扫描仪。
2. 从拍摄到可旋转的 3D 场景有一条可重复的命令行流程。
3. 重建结果不是一段固定视角的视频，而是能自由换角度看细节的 3D 表示。

推荐成片镜头：桌上放一个玩具或一盆植物 → 小车绕它转一圈，屏幕显示采集帧数 → 电脑终端滚动 COLMAP 和训练日志 → 浏览器里拖动鼠标环绕模型 → 镜头从模型切回真实物体，再切回模型放大细节。

## 2. 场景与范围

### 2.1 目标场景

- 桌面物体：玩具、鞋、包、盆栽、小型雕塑，尺寸 20–60 cm。
- 房间角落：一张桌子、一面摆件墙、一个沙发角，范围约 3 m × 3 m。
- 产品展示：同一物体放在纯色桌面上，绕 360° 拍摄，输出可交互网页。

### 2.2 本期要做

- 手机视频或照片采集，带简单的清晰度和覆盖检查。
- 视频抽帧、COLMAP 位姿估计、`splatfacto` 训练、Gaussian Splat 导出。
- 用 SuperSplat 或 gsplat.js 在浏览器查看。
- 生成一段 10–15 秒的环绕展示视频。
- 把采集、训练、导出写成可重复的脚本和文档。

### 2.3 本期不做

- 不做实时 3DGS；首版是离线重建，训练需要几分钟到几十分钟。
- 不做动态场景；人、宠物、风扇、窗帘等运动物体会破坏重建。
- 不保证透明、镜面、纯白墙、细密重复纹理的物体能成功。
- 不做厘米级测量或 CAD 级精度；COLMAP 路径的输出尺度是任意的。
- 不做手机端训练；8 GB 显存的 PC 已是最低配置。
- 不把 3DGS 说成“完整 3D 模型”；它是用于新视角渲染的 Gaussian 表示，不能直接当网格做物理仿真。

### 2.4 最小准备

| 项目 | 要求 |
| --- | --- |
| 底盘 | 1 台 OpenBot，手机支架可抬高到 25–35 cm |
| 手机 | 1 台 Android，能拍 1080p30 视频或连续照片 |
| PC | Windows + NVIDIA GPU，至少 8 GB 显存，CUDA 可用 |
| 软件 | COLMAP、ffmpeg、Nerfstudio 1.1.5、gsplat 1.4.0 |
| 对象 | 有纹理、哑光、静止的 20–60 cm 物体；或 3 m × 3 m 的室内角落 |

## 3. 技术选型

| 环节 | 选型 | 理由 |
| --- | --- | --- |
| 位姿估计 | COLMAP（视频/照片）或 ARKit（iPhone） | COLMAP 通用；ARKit 可直接给位姿和深度 |
| 重建 | Nerfstudio `splatfacto` | 现成、文档全、支持 3DGS 训练与导出 |
| 高斯光栅化 | `gsplat` | 与 Nerfstudio 集成，速度比原始实现更适合消费级 GPU |
| 导出 | `ns-export gaussian-splat` | 输出 `.ply`，SuperSplat/gsplat.js 可直接读 |
| 查看 | SuperSplat 或 gsplat.js | 浏览器即可，便于拍视频和分享 |
| 环绕视频 | Nerfstudio 渲染或浏览器录屏 | 不依赖额外剪辑软件也能出片 |

选择 `splatfacto` 而不是 NeRF 的原因：3DGS 在浏览器里实时旋转更流畅，视觉上更像“可以拿在手里看的 3D 物件”，更适合短视频展示。

## 4. 三条采集路径

### 4.1 路径 A：手机视频（MVP，推荐先做）

- 手机固定在小车支架上，横屏 1080p、30 fps。
- 手机支架抬高到离地约 25–35 cm，镜头略向下 10–15°；如果小车机位太低拍不到桌面，先用手持或三脚架拍一版作为质量基线，再复现到车上。
- 绕物体或房间角落走 1–2 圈，30–60 秒。
- 电脑用 `ns-process-data video` 抽 80–150 帧并跑 COLMAP。
- 优点：采集最简单，适合快速拍视频。
- 缺点：视频压缩和运动模糊会降低 COLMAP 成功率；需要慢速、稳定。

### 4.2 路径 B：手机照片连拍（质量更稳）

- 复用 09 PhotoBot 的相机管线，每 0.5–1 秒拍一张，走一圈得到 80–150 张。
- 用拉普拉斯方差过滤模糊帧，用检测器保证主体始终在画面内。
- 优点：单张快门更快、清晰度更高，COLMAP 更稳。
- 缺点：采集时间长，存储更大。

### 4.3 路径 C：iPhone ARKit 位姿（后续增强）

- 使用 NeRFCapture 风格的 iOS 采集，直接得到每帧的 `transform_matrix`、内参和 LiDAR 深度。
- 用现有 `openbene_local/scratch/nerfcapture2nerf.py` 把采集流保存成 Nerfstudio 数据集。
- 跳过 COLMAP，尺度为米制，适合“物体真实尺寸 + 快速预览”。
- 限制：需要 iPhone；深度质量受距离和材质影响；不是首版必经路径。

首版把 A 作为主路径，B 作为质量增强；C 作为后续可选。

## 5. 采集规范

### 5.1 物体扫描

- 物体放在有纹理的桌面上，背景不要与主体同色。
- 绕物体走两圈：第一圈低机位（镜头约与物体中部同高），第二圈高机位（向下 20–30°）。
- 半径 1.0–1.5 m；每圈 20–30 秒；相邻帧视角重叠至少 70%。
- 物体始终占画面 40–60%；不要忽远忽近，不要频繁变焦。
- 光线均匀，避免窗户直射造成高光和硬阴影。
- 镜头锁定曝光、白平衡和焦点；不要用闪光灯。
- 快门尽量 1/60 s 或更快；ISO 尽量低；避免走动带来的上下抖动。

### 5.2 房间角落

- 范围控制在 3 m × 3 m 内，先绕外围走一圈，再走近补细节。
- 每面墙至少拍到 3 个有纹理的区域，避免大面积纯白墙。
- 不要拍到镜子、电视屏幕、玻璃柜等强反射面；无法避免时在后期裁掉。
- 人和宠物清场；窗帘、风扇、流水等动态物体停掉。

### 5.3 失败预警

出现以下情况直接重拍，不要指望训练修复：

- 画面大面积运动模糊。
- 主体出画超过 10% 的帧。
- 只有单侧视角，没有绕到背面。
- 场景里有明显运动物体。
- 大量纯色墙面、镜面或透明物体。
- 光线在拍摄过程中明显变化（自动曝光未锁定）。

## 6. 数据管线

```text
手机视频/照片
  -> 抽帧 + 模糊过滤 + 尺寸统一
  -> COLMAP 特征匹配 + 相机位姿
  -> transforms.json + images/
  -> splatfacto 训练
  -> gaussian-splat 导出 .ply
  -> SuperSplat / gsplat.js 查看
  -> 环绕视频 / 网页分享
```

### 6.1 目录约定

```text
openbene_local/artifacts/
  captures/
    2026-12-16_toy/
      raw/                 # 手机原始视频或照片
      frames/              # 抽帧后的图
      data/                # ns-process-data 输出
      outputs/             # 训练结果
      exports/             # .ply / .splat
```

每次采集一个目录，目录名带日期和对象名，避免覆盖。

手机视频优先用 USB 文件传输或 `adb pull` 拷到 `raw/`，稳定且快；需要边拍边传时再用 05 的 Zenoh 采集链路。

### 6.2 视频抽帧与位姿

先确认 COLMAP 可用：

```powershell
colmap -h
```

当前环境的 Nerfstudio 虚拟环境已经可用，但 `colmap` 尚未加入 PATH。M0 先安装 Windows 版 COLMAP，并把 `colmap.exe` 所在目录加入 PATH，或在命令里用 `--colmap-cmd` 指定完整路径。

```powershell
$py = ".\openbene_local\artifacts\.venv-nerfstudio\Scripts\python.exe"
$scan = ".\openbene_local\artifacts\captures\2026-12-16_toy"

& $py -m nerfstudio.scripts.process_data video `
  --data "$scan\raw\scan.mp4" `
  --output-dir "$scan\data" `
  --num-frames-target 120 `
  --matching-method sequential `
  --num-downscales 2
```

说明：

- `--num-frames-target 120` 是目标抽帧数，实际数量会略有出入。
- 视频是连续绕行，`sequential` 匹配比 `exhaustive` 快很多；如果 COLMAP 注册率低，再改 `exhaustive` 重跑。
- `--num-downscales 2` 控制生成的金字塔层数；8 GB 显存训练时再用 `camera-res-scale-factor` 降分辨率。
- 如果视频本身够清晰，也可以先用 ffmpeg 按固定间隔抽帧，再走 `images` 子命令。

### 6.3 照片目录

```powershell
& $py -m nerfstudio.scripts.process_data images `
  --data "$scan\frames" `
  --output-dir "$scan\data" `
  --matching-method exhaustive `
  --num-downscales 2
```

照片数量超过 150 张时，优先用 `vocab_tree` 或先做一遍模糊过滤，避免 COLMAP 匹配时间失控。

### 6.4 用现有 ARKit 数据跳过 COLMAP

现有 20 帧样例：

```text
openbene_local/artifacts/tmp/session_1775529236_tail20_subset/
  images/            # 20 张 JPG
  depth/             # 对应的深度图
  transforms.json    # 已含 transform_matrix、内参、时间戳
```

用 `images` 子命令并跳过 COLMAP，可以快速验证训练管线：

```powershell
& $py -m nerfstudio.scripts.process_data images `
  --data ".\openbene_local\artifacts\tmp\session_1775529236_tail20_subset" `
  --output-dir ".\openbene_local\artifacts\captures\m0_arkit_subset\data" `
  --skip-colmap
```

这条路径只验证“位姿文件能被 Nerfstudio 读取、能开始训练”，不代表 20 帧足以生成高质量模型。

## 7. 训练与导出

### 7.1 先跑预览

8 GB 显存先用低分辨率、少迭代确认链路：

```powershell
& $py -m nerfstudio.scripts.train splatfacto `
  --data "$scan\data" `
  --output-dir "$scan\outputs" `
  --max-num-iterations 7000 `
  --pipeline.datamanager.camera-res-scale-factor 0.5 `
  --viewer.quit-on-train-completion True `
  --vis viewer
```

- 预览阶段看的是“有没有明显 floaters、主体是否成形、相机轨迹是否合理”。
- 7000 步只用于判断采集质量，不作为最终成片。
- Windows 上 `torch.compile` 不可用，启动时会打印 `RuntimeWarning`，属于预期现象，训练仍可继续。

### 7.2 最终训练

```powershell
& $py -m nerfstudio.scripts.train splatfacto `
  --data "$scan\data" `
  --output-dir "$scan\outputs" `
  --max-num-iterations 30000 `
  --pipeline.datamanager.camera-res-scale-factor 0.5 `
  --viewer.quit-on-train-completion True `
  --vis viewer
```

如果 8 GB 显存仍 OOM，按顺序降级：

1. `camera-res-scale-factor` 从 0.5 降到 0.35。
2. 输入帧从 150 张降到 80–100 张，优先保留覆盖角度均匀的帧。
3. 分辨率从 1080p 降到 720p。
4. 最终训练迭代从 30000 降到 15000，先保证能出片，再补质量。

### 7.3 找到配置并导出

Nerfstudio 每次训练会在 `outputs/<experiment>/<method>/<timestamp>/` 下生成 `config.yml`。先找到最新一份：

```powershell
$config = Get-ChildItem "$scan\outputs" -Recurse -Filter config.yml |
  Sort-Object LastWriteTime -Descending |
  Select-Object -First 1 -ExpandProperty FullName
$config
```

导出 Gaussian Splat：

```powershell
& $py -m nerfstudio.scripts.exporter gaussian-splat `
  --load-config $config `
  --output-dir "$scan\exports"
```

输出通常是 `splat.ply`。如果后续查看器需要 `.splat` 格式，用 SuperSplat 打开 `.ply` 后另存即可。

### 7.4 生成环绕视频

两种做法：

- 浏览器录屏：在 SuperSplat 里用轨道旋转，OBS 录 10–15 秒，最省事。
- Nerfstudio 渲染：用相机路径渲染固定轨迹，适合做稳定的展示片。

首版优先浏览器录屏，等成片流程稳定后再补自动相机路径。

## 8. 当前环境基线

2026-12-16 在本机验证：

| 项目 | 结果 |
| --- | --- |
| 虚拟环境 | `openbene_local/artifacts/.venv-nerfstudio` 可用 |
| Nerfstudio | `1.1.5` |
| gsplat | `1.4.0` |
| PyTorch | `2.11.0+cu128` |
| CUDA | 可用 |
| GPU | NVIDIA GeForce RTX 5060 Laptop GPU，8 GB 显存 |
| COLMAP | 尚未在 PATH，需要 M0 安装 |
| ffmpeg | 已安装 |
| 现有样例 | `session_1775529236_tail20_subset`，20 张图 + 深度 + `transforms.json` |

已确认 `nerfstudio` 和 `gsplat` 可以导入、CUDA 可用；尚未用这套 20 帧样例完成一次成片级训练。文档里的时间预算是工程估算，最终以本机实测为准。

### 8.1 8 GB 显存的时间预算

| 数据量 | 预览 7000 步 | 最终 30000 步 | 说明 |
| --- | --- | --- | --- |
| 20 帧 ARKit 样例 | 约 2–5 分钟 | 约 8–15 分钟 | 只适合链路验证 |
| 80–100 帧物体 | 约 5–10 分钟 | 约 15–30 分钟 | 0.5 分辨率，目标成片 |
| 150 帧房间角落 | 约 10–20 分钟 | 约 30–60 分钟 | 可能需要降分辨率或减帧 |

以上不含 COLMAP；COLMAP 在 100 帧规模通常还要几分钟到十几分钟。

## 9. 质量控制

### 9.1 输入质量

| 检查 | 方法 | 门槛 |
| --- | --- | --- |
| 模糊 | 拉普拉斯方差，按帧排序 | 丢掉最差 10–20% |
| 覆盖 | 统计相机方位角，画出轨迹 | 至少覆盖 180°，目标 360° |
| 重叠 | 相邻帧特征匹配数 | 相邻帧至少 30 个有效匹配 |
| 曝光 | 直方图高光/阴影裁切 | 高光裁切 < 5%，阴影裁切 < 10% |
| 动态物体 | 人工抽查 + 帧差 | 主体区域外无持续运动 |

### 9.2 COLMAP 质量

- 注册帧数 / 输入帧数 ≥ 80% 为合格；低于 70% 直接重拍或改匹配策略。
- 中位重投影误差 ≤ 1.5 px；明显离群的相机要剔除。
- 相机轨迹应连续、闭合；出现大段跳跃说明匹配错了。
- 如果只有局部注册成功，训练结果会只重建出一小块，不要硬调参数掩盖采集问题。

### 9.3 训练结果

- 环绕一圈，主体从各个角度看都成形，没有大面积空洞。
- 没有明显 floaters（漂浮噪点）遮挡主体。
- 细节（文字、纹理、边缘）在近距离可辨认。
- 背景可以略糊，但主体轮廓不能糊成一团。
- PSNR 只作为参考，最终以人眼环绕检查为准。

### 9.4 后处理

- 用 SuperSplat 裁掉多余背景、清理明显 floaters。
- 需要网页分享时导出 `.splat` 或压缩后的 `.ply`。
- 不要过度清理到主体边缘缺损；短视频里保留一点背景反而更自然。

## 10. 尺度、坐标系与对齐

- COLMAP 输出的尺度是任意的，不能直接当米制尺寸。
- 需要真实尺寸时，在场景里放一个已知长度的标尺，训练后按标尺缩放。
- ARKit 路径的输出是米制，但会有漂移；短距离物体扫描比大房间更稳。
- 3DGS 的世界坐标由训练数据决定；查看器里只需要绕主体转，不要求与房间平面严格对齐。
- 如果要做“模型放回桌面”的合成，需要额外的平面检测和手动对齐，首版不做。

## 11. 状态机与失败处理

```text
IDLE -> CAPTURING -> TRANSFERRING -> POSE_ESTIMATION -> TRAINING -> EXPORTING -> REVIEW
任意状态 --不可恢复错误--> FAILED
```

| 状态 | 动作 | 失败条件 | 处理 |
| --- | --- | --- | --- |
| `CAPTURING` | 手机绕行拍摄 | 模糊过多、主体出画 | 立即重拍 |
| `TRANSFERRING` | 传到 PC | 断网、文件不完整 | 重传，校验文件数 |
| `POSE_ESTIMATION` | 抽帧 + COLMAP | 注册率 < 70% | 改匹配策略或重拍 |
| `TRAINING` | splatfacto | OOM、NaN、崩溃 | 降分辨率/减帧/减迭代 |
| `EXPORTING` | 导出 `.ply` | 配置缺失、磁盘满 | 保留 checkpoint，补导出 |
| `REVIEW` | 浏览器检查 | 明显空洞/floaters | 回采集或后处理 |

失败时保留原始视频、抽帧和日志；不要只留一个训练失败的输出目录，否则无法判断是采集问题还是参数问题。

## 12. 接口与代码落点

首版以脚本为主，不急着做完整 App。建议目录：

```text
demos/11-3dgs-scan/
  1-setup/README.md                 # COLMAP、CUDA、Nerfstudio 安装
  2-app/
    scripts/run_pipeline.ps1        # 抽帧、训练、导出一条龙
    scripts/check_frames.py         # 模糊/覆盖检查
    scripts/serve_viewer.ps1        # 本地静态服务器
    viewer/index.html               # gsplat.js 查看页（可选）
  3-docs/DESIGN.md
  4-video/README.md
```

### 12.1 管线脚本接口

```powershell
.\2-app\scripts\run_pipeline.ps1 `
  -Input "C:\path\scan.mp4" `
  -Name "2026-12-16_toy" `
  -Frames 120 `
  -Iterations 30000 `
  -ResolutionScale 0.5
```

脚本职责：

1. 创建 `captures/<Name>/raw`、`data`、`outputs`、`exports`。
2. 调用 `ns-process-data`，失败时保留日志并退出。
3. 检查 `transforms.json` 和注册帧数，低于门槛直接报错。
4. 调用 `ns-train splatfacto`。
5. 找到最新 `config.yml`，调用 `ns-export gaussian-splat`。
6. 输出最终 `.ply` 路径和训练耗时。

### 12.2 查看器接口

gsplat.js 页面按官方示例组织，核心是“加载 `.splat` 到场景，再用轨道控制器渲染”：

```javascript
import * as SPLAT from "gsplat";

const renderer = new SPLAT.WebGLRenderer(canvas);
const scene = new SPLAT.Scene();
const camera = new SPLAT.Camera();
const controls = new SPLAT.OrbitControls(camera, renderer.canvas);

await SPLAT.Loader.LoadAsync("model.splat", scene);

function frame() {
  controls.update();
  renderer.render(scene, camera);
  requestAnimationFrame(frame);
}
frame();
```

以上是简化示例，具体构造参数以所用 gsplat.js 版本为准。首版可以直接用 SuperSplat，省去自己写查看器；需要嵌入 OpenBene 网页时再补 gsplat.js 页面。

## 13. 里程碑

| 阶段 | 内容 | 预估 | 验收 |
| --- | --- | --- | --- |
| M0 | 安装 COLMAP；用 20 帧 ARKit 样例跑通 `skip-colmap` 训练与导出 | 1 天 | 得到 `.ply`，SuperSplat 能打开 |
| M1 | 手机视频 → 抽帧 → COLMAP → splatfacto 预览 | 1–2 天 | 100 帧物体，COLMAP 注册率 ≥ 80%，预览能看出主体 |
| M2 | 最终训练 + 导出 + 浏览器环绕 | 1–2 天 | 30k 步成片，360° 可看，无明显空洞 |
| M3 | 采集规范、模糊过滤、覆盖检查、一键脚本 | 1–2 天 | 连续拍 3 个物体，至少 2 个一次成功 |
| M4 | 拍摄脚本、网页/视频输出、文档 | 1–2 天 | 10–15 秒环绕视频 + 可分享网页 |

M0 + M1 完成即可拍“手机拍一圈 → 电脑重建”的第一版视频；M2 完成后再拍“浏览器自由旋转”的成片。

## 14. 测试与验收

### 14.1 管线测试

- 用固定 20 帧样例跑 `skip-colmap`，确认不同机器上都能生成 `transforms.json` 并开始训练。
- 用同一段视频重复抽帧，确认帧数和随机种子可控。
- 人为删除一张图，确认脚本能报错而不是静默产出空模型。
- 人为把输出目录设为只读，确认脚本给出明确错误。

### 14.2 重建验收

| 用例 | 通过标准 |
| --- | --- |
| 20 cm 玩具，80–120 帧 | 360° 可辨认，颜色和轮廓正确，无明显 floaters |
| 50 cm 盆栽，100–150 帧 | 叶片大致成形，花盆完整，不出现大面积空洞 |
| 3 m × 3 m 角落，150–250 帧 | 主要家具和墙面可辨认，相机轨迹闭合 |
| 重复拍同一物体 3 次 | 至少 2 次达到可用质量 |
| 8 GB 显存 | 100 帧、0.5 分辨率、30k 步不 OOM |

### 14.3 展示验收

- 导出的 `.ply` 在 SuperSplat 里 30 秒内打开。
- 环绕视频 10–15 秒，画面稳定，无浏览器 UI 入镜。
- 网页在普通笔记本浏览器可交互（中小模型），不要求独立显卡。
- 观众能在 5 秒内看出“这是刚刚那个真实物体”。

## 15. 风险与对策

| 风险 | 影响 | 对策 |
| --- | --- | --- |
| 运动模糊 | COLMAP 匹配失败、模型糊 | 慢走、锁定曝光、提高快门、抽帧时过滤模糊帧 |
| 纹理不足/纯色墙 | 位姿估计失败 | 加有纹理的背景板；换角度；避免大面积白墙 |
| 透明/镜面/反光 | 重建出现空洞或鬼影 | 首版排除这类物体；换哑光材质对象；必要时贴哑光纸 |
| 8 GB 显存不足 | OOM、训练中断 | 降分辨率、减帧、减迭代；先预览再最终训练 |
| COLMAP 注册率低 | 只重建出局部 | 改 `exhaustive`/`vocab_tree`；检查轨迹和重叠；重拍 |
| Windows 不支持 `torch.compile` | 训练变慢 | 接受警告；用预览模式；必要时换 Linux/WSL |
| 尺度不真实 | 无法测量尺寸 | 放标尺；ARKit 路径；文档明确“任意尺度” |
| 动态物体 | 鬼影、floaters | 清场；停掉风扇/窗帘；拍摄前静止 3 秒 |
| 训练时间长 | 拍摄节奏慢 | 预览 7k 步先看效果；缓存数据；固定参数 |
| 存储占用 | 磁盘满 | 每帧 JPG + 深度可能数百 MB；定期清理失败数据 |

## 16. 拍摄脚本

1. 0–5 s：桌上放一个颜色鲜明的玩具，小车停在一侧，手机支架对准。
2. 5–12 s：小车绕玩具走第一圈，屏幕角落显示“已采集 38 帧 / 覆盖 120°”。
3. 12–18 s：第二圈略高机位，显示“已采集 96 帧 / 覆盖 300°”，然后停车。
4. 18–24 s：切到电脑，视频传到 `captures/`，终端开始抽帧和 COLMAP，日志快速滚动。
5. 24–32 s：训练进度条和损失曲线；用延时摄影压缩等待时间。
6. 32–40 s：SuperSplat 打开 `.ply`，鼠标环绕一圈，放大玩具脸部细节。
7. 40–46 s：分屏：左边真实玩具，右边 3DGS 模型，同步旋转。
8. 结尾卡：`OpenBot 3DGS Scan — 拍一圈，得到一个可以走进去的瞬间`。

拍摄要点：采集时人不要入镜；桌面背景比主体稍暗；模型展示用深色背景更显细节；训练等待用延时，不要拍真实等待；结尾一定要有“真实物体 vs 模型”的对照，观众才容易理解。

## 17. 后续扩展

- 小车自动绕行采集：用 06 的定位或简单的视觉伺服走固定圆弧，减少人工遥控。
- 手机端预览：采集时用 COLMAP 的稀疏点云或 ARKit 网格给出覆盖提示，避免拍完才发现缺一面。
- 多物体扫描：一次采集多个物体，导出多个可单独查看的 splat。
- 与 09 PhotoBot 联动：先抓拍一张高质量封面图，再绕行扫描。
- 与 10 双机位联动：广角机拍环境、特写机拍细节，各自贡献不同视角的帧。
- 网页嵌入：用 gsplat.js 把模型嵌到 OpenBene 的项目页，支持鼠标/触摸旋转。

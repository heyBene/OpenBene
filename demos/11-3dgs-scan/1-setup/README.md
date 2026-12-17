# 11 3DGS 扫描准备

本 demo 直接调用现成 Nerfstudio 与 COLMAP，不实现重建算法。手机用系统相机拍视频或连拍照片，电脑训练并导出 PLY。无需安装专用手机应用。

脚本与数据检查使用 Python 3.10+ 标准库。实际训练还需具备可运行 splatfacto 的 Nerfstudio、gsplat、PyTorch CUDA 环境与 NVIDIA GPU。gsplat 若需编译扩展，还需要 Ninja、CUDA Toolkit 和 C++ 编译器。Windows 使用 x64 Visual Studio 开发者终端，Toolkit 与 PyTorch CUDA 版本需兼容。视频和普通照片路径另需 ffmpeg、ffprobe、colmap 加入 PATH。

仓库本机已有环境可这样检查。在仓库根目录运行 PowerShell。

```powershell
$scanPython = ".\openbene_local\artifacts\.venv-nerfstudio\Scripts\python.exe"
& $scanPython demos/11-3dgs-scan/2-app/scan.py --check
```

已有位姿数据无需 COLMAP，可把数据目录传给检查命令。

```powershell
& $scanPython demos/11-3dgs-scan/2-app/scan.py openbene_local/artifacts/tmp/session_1775529236_tail20_subset --check
```

检查返回非零时按 errors 列表修复环境。脚本会把当前 Python 所在的 Scripts/bin 加入子进程 PATH，解决未激活虚拟环境时找不到已安装 Ninja 的情况。

2026-12-17 本机检查确认 GPU 可用，PyTorch 为 2.11.0+cu128，而当前 nvcc 来自 CUDA Toolkit 13.0，当前终端还找不到 cl.exe。需在 x64 开发者终端使用与现有 PyTorch CUDA 12.8 配套的 Toolkit，或配置一套彼此兼容的训练环境。当前交付没有改动系统 CUDA 或替换现有 PyTorch。视频路径中的 COLMAP 也尚未在本机 PATH 中。

拍摄静止、有纹理、光照稳定的物体，缓慢环绕一圈，视角充分重叠。避免动态人宠、玻璃和镜面。先用低迭代预览验证数据，再进行完整训练。

[运行](../2-app/README.md) · [验证与边界](../3-docs/README.md)

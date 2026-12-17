# 11 3DGS 扫描运行

从仓库根目录执行。python 应指向已配置好的 Nerfstudio 环境。输出目录必须不存在，避免覆盖已有训练结果。

视频路径会抽帧、运行 COLMAP、训练和导出。

```powershell
python demos/11-3dgs-scan/2-app/scan.py scan.mp4 openbene_local/artifacts/captures/toy_preview --dry-run
python demos/11-3dgs-scan/2-app/scan.py scan.mp4 openbene_local/artifacts/captures/toy_preview --frames 120 --steps 7000
```

照片目录自动调用 images 处理。将 scan.mp4 换成只包含 JPG/PNG 的目录即可。

已有 Nerfstudio transforms.json、内参和对应图片的目录可直接训练，跳过抽帧与 COLMAP。

```powershell
python demos/11-3dgs-scan/2-app/scan.py registered_scene --validate-only
python demos/11-3dgs-scan/2-app/scan.py registered_scene openbene_local/artifacts/captures/posed_preview --steps 7000
```

--dry-run 打印计划，不检查 GPU、不执行外部命令、不创建输出目录。导出时显示的 <training-run> 是示意位置，真实执行会查找本次生成的唯一 config.yml。--validate-only 只检查位姿、内参及图片路径，也可用普通 Python 执行。

输出包含以下文件。

| 文件 | 含义 |
| --- | --- |
| data/ | 视频或普通照片的 Nerfstudio 数据 |
| outputs/ | splatfacto 配置与检查点 |
| exports/*.ply | 导出的 Gaussian splat |
| process_data.log、train.log、exporter.log | 各阶段完整输出 |
| run.json | 输入、参数、完成或失败状态 |

失败时停止后续阶段并保留日志，换新输出目录重试。环境检查失败时尚未创建输出目录。没有自动恢复训练或自动覆盖功能。训练期间使用 Nerfstudio 自带 viewer，导出后使用现有 PLY 查看器检查场景，应用不内置查看器。

[准备](../1-setup/README.md) · [验证与边界](../3-docs/README.md)

# 4. 视频：跟随的备用机位（V3 备用）

> 主用方案是 [`demos/04-follow-cam`](../../04-follow-cam/4-video/README.md)，画面没有框和 HUD。
> 这个 App 的 TRACK 模式作为备用：没有可用 iPhone、或 FollowCam 没装好时用它拍。

## 演示录像

[`robot_and_controller__app_video.mp4`](robot_and_controller__app_video.mp4)

| 项目 | 值 |
| --- | --- |
| 内容 | Robot 角色与 Controller 角色的连接和操作演示 |
| 规格 | 1920×1080、30fps、5 分 01 秒、约 270 MB |
| 存储 | Git LFS（超过 GitHub 单文件 100 MB 上限，不能直接入库） |

克隆仓库后如果只看到一个小文本文件，说明没装 Git LFS：

```bash
git lfs install
git lfs pull
```

## 用 TRACK 拍要注意

| 问题 | 处理 |
| --- | --- |
| 画面有跟随框 | 后期裁掉，或用构图把目标放在框外 |
| 有 HUD 读数 | 右上角 Hide 只能隐藏文字，框和底部控件还在 |
| 和 A 机对齐 | 开拍前拍手，两台都录到 |

## 镜头

和 V3 一致：B 在车头 10–15cm 录主观视角，A 侧后跟拍。

完整分镜见 [`docs/showcase/video-shooting-plan.zh-CN.md`](../../../docs/showcase/video-shooting-plan.zh-CN.md) 的 V3 一节。


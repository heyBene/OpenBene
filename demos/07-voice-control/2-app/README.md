# OpenBene 语音控制（独立项目）

> 状态：**暂停开发**（2026-12-03）· M0 已完成 · 版本 0.1.0
>
> 暂停原因：拍摄展示视频优先。V4 语音片段暂用第三方闭源 App 实现，
> 本项目恢复开发后从 M1 继续；M1 完成前不用于拍摄。

## 项目定位

把「说一句话，小车就动」做成一个独立、可复用的 PC 端服务。它不嵌在手机 App 里，也不把大模型塞进手机：手机继续做身体，电脑做大脑。

```text
麦克风 → 语音识别 → 固定指令匹配 → 安全层 → WebSocket → 手机 App → 小车
```

## 非目标（本阶段不做）

- 不做开放式对话，不回答与小车无关的问题
- 不做手机端离线大模型
- 不绕过现有 App 的驱动协议，不直接操作电机
- 不替代急停按钮等硬件安全措施

## 目录

```text
demos/07-voice-control/2-app/
├─ README.md
├─ pyproject.toml
├─ docs/
│  ├─ architecture.md     架构与安全边界
│  └─ plan.md             阶段计划与验收
├─ src/voice_control/
│  ├─ intents.py          固定指令词表与匹配
│  ├─ safety.py           限速、限时、限频、看门狗
│  ├─ driver.py           指令 → drive/stop
│  ├─ bridge.py           干跑 / WebSocket 传输
│  ├─ asr.py              语音识别接口（当前为文本输入）
│  ├─ llm.py              可选的 LLM 意图层（只输出固定动作）
│  └─ cli.py              命令行入口
└─ tests/                 intents 与 safety 的单元测试
```

## 快速开始

```bash
cd demos/07-voice-control/2-app
python -m pip install -e .
python -m unittest discover -s tests -q

# 不接硬件，先看指令对不对
python -m voice_control.cli --text "前进" --dry-run

# 接手机 App（手机端先开好 WebSocket 服务）
python -m voice_control.cli --interactive --endpoint ws://192.168.1.23:8765
```

## 指令集（MVP）

| 说 | 动作 |
| --- | --- |
| 前进 / 往前 / forward | 双轮同速前进 |
| 后退 / backward | 双轮同速后退 |
| 左转 / 向右 | 差速转向 |
| 停 / 停下 / stop | 立即停车（不受限频） |
| 过来 / come | 交给 App 的前进模式 |
| 跟着我 / follow | 交给 App 的跟随模式 |
| 慢一点 / 快一点 | 调整基础速度 |

## 安全默认值

| 项 | 默认 |
| --- | --- |
| 最大速度 | 0.35（协议范围 -1~1） |
| 单次动作时长 | 0.8 s，上限 2 s |
| 指令最小间隔 | 0.3 s |
| 无指令自动停车 | 3 s |
| 急停 | 永远优先，绕过限频 |

## 里程碑

- **M0 立项**：目录、架构、计划、核心代码与测试（本次完成）。
- **M1 固定指令 MVP**：接入真实语音识别，端到端跑通，可拍视频。
- **M2 自然语言**：电脑端 LLM 把复合表达拆成固定动作。
- **M3 工程化**：日志、配置、异常恢复、多语言、可选的端侧模型。

## 与其他项目的关系

- 传输复用 `demos/02-mobile-control/2-app` 的 WebSocket 命令协议：`{cmd: drive, val: [左, 右]}`。
- 语音服务只跑在电脑端，不改手机 App。
- 展示视频 V4 依赖本项目 M1；M1 完成前，视频里不能把它演成已有功能。

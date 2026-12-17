# 08 实现与复用

08 的 FindFollowActivity 继承 04 的 MainActivity，只在控制条增加「选图」。使用 Android 系统文档选择器和 ImageDecoder 读取并缩小图片，再调用 04 的 Detector。参考图和相机使用各自的 TFLite Interpreter，避免并发访问同一个实例。

ReferenceTarget 过滤人、狗、猫及低于 0.5 的检测结果，选择最高置信度类别。用户确认后调用 FollowSession.setTarget，后续相机帧、目标跟踪、差速控制和 BLE 全部走 04 原有代码。识别在后台串行执行，切后台或重新选图后丢弃过期结果。

04 暴露控制条扩展入口，默认行为不变。Detector 增加 Bitmap 输入，并修正多输出张量调用为 runForMultipleInputsOutputs。08 通过 sourceSets 引入自己的入口和测试，复用 04 的依赖、资源、模型和 Gradle wrapper。包名与 manifest 独立，避免覆盖原版应用。

Android Camera2 路径没有提供有效场景距离，FollowSession 的 stopWhenNear 为 false。本版仅复用已有丢目标、后台、碰撞及链路异常处理，不承诺以米为单位的停车距离。没有主动扫描，也未完成设计稿中的 M1 全部要求。

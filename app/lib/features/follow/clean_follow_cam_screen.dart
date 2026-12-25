import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/chassis/chassis_controller.dart';
import '../../core/tracking/follow_controller.dart';
import '../../core/tracking/follow_models.dart';
import '../../core/vision/native_camera_preview.dart';
import 'target_picker_sheet.dart';

/// Clean landscape fullscreen follow camera inspired by `demos/04-follow-cam`:
/// zero bounding boxes, zero HUD; tap anywhere to reveal a 5s auto-hiding strip.
class CleanFollowCamScreen extends StatefulWidget {
  const CleanFollowCamScreen({super.key});

  @override
  State<CleanFollowCamScreen> createState() => _CleanFollowCamScreenState();
}

class _CleanFollowCamScreenState extends State<CleanFollowCamScreen> {
  bool _controlsVisible = true;
  Timer? _hideTimer;

  @override
  void initState() {
    super.initState();
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    _scheduleHide();
  }

  @override
  void dispose() {
    _hideTimer?.cancel();
    unawaited(
      SystemChrome.setPreferredOrientations(const [
        DeviceOrientation.portraitUp,
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]),
    );
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _toggleControls() {
    setState(() => _controlsVisible = !_controlsVisible);
    _scheduleHide();
  }

  void _scheduleHide() {
    _hideTimer?.cancel();
    if (!_controlsVisible) return;
    _hideTimer = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _controlsVisible = false);
    });
  }

  List<TargetClass> _visibleTargets(TargetClass current) {
    if (TargetClass.quickPresets.contains(current)) {
      return TargetClass.quickPresets;
    }
    return <TargetClass>[current, ...TargetClass.quickPresets];
  }

  Future<void> _openTargetPicker(
    BuildContext context,
    FollowController follow,
  ) async {
    _hideTimer?.cancel();
    final picked = await showFollowTargetPicker(
      context,
      current: follow.targetClass,
    );
    if (picked != null && mounted) {
      await follow.setTargetClass(picked);
    }
    if (mounted) _scheduleHide();
  }

  @override
  Widget build(BuildContext context) {
    final follow = context.watch<FollowController>();
    final chassis = context.watch<ChassisController>();

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          follow.stopFollowing(reason: '退出纯净拍摄');
        }
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggleControls,
          child: Stack(
            fit: StackFit.expand,
            children: [
              const NativeCameraPreview(),
              if (follow.pending && follow.countdownSeconds != null)
                Center(
                  child: Text(
                    '${follow.countdownSeconds}',
                    style: TextStyle(
                      fontSize: 96,
                      fontWeight: FontWeight.bold,
                      color: Colors.white.withValues(alpha: 0.85),
                    ),
                  ),
                ),
              AnimatedPositioned(
                duration: const Duration(milliseconds: 200),
                left: 16,
                right: 16,
                bottom: _controlsVisible ? 16 : -100,
                child: Material(
                  color: Colors.black.withValues(alpha: 0.72),
                  borderRadius: BorderRadius.circular(18),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: chassis.isConnected
                                ? OpenBeneTheme.success
                                : Colors.grey,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final target in _visibleTargets(
                                  follow.targetClass,
                                ))
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: ChoiceChip(
                                      label: Text(target.label),
                                      selected: follow.targetClass == target,
                                      onSelected: (_) {
                                        unawaited(
                                          follow.setTargetClass(target),
                                        );
                                        _scheduleHide();
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          avatar: const Icon(Icons.search, size: 16),
                          label: const Text('搜索'),
                          onPressed: () =>
                              unawaited(_openTargetPicker(context, follow)),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: (follow.active || follow.pending)
                                ? OpenBeneTheme.danger
                                : OpenBeneTheme.brandSeed,
                          ),
                          onPressed: () {
                            if (follow.active || follow.pending) {
                              follow.stopFollowing();
                            } else {
                              follow.startFollowing(delayS: 3.0);
                            }
                            _scheduleHide();
                          },
                          child: Text(
                            (follow.active || follow.pending) ? '停止' : '开始',
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          color: Colors.white,
                          tooltip: '退出纯净拍摄',
                          onPressed: () {
                            follow.stopFollowing(reason: '退出纯净拍摄');
                            Navigator.of(context).pop();
                          },
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

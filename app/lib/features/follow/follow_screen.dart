import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/chassis/chassis_controller.dart';
import '../../core/tracking/follow_controller.dart';
import '../../core/tracking/follow_models.dart';
import '../../core/vision/native_camera_preview.dart';
import 'clean_follow_cam_screen.dart';
import 'target_picker_sheet.dart';

class FollowScreen extends StatelessWidget {
  const FollowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final follow = context.watch<FollowController>();
    final chassis = context.watch<ChassisController>();
    final opts = follow.options;

    final distanceLabel = switch (opts.distanceMode) {
      DistanceControlMode.lidarMetric =>
        follow.distanceM != null
            ? 'LiDAR ${follow.distanceM!.toStringAsFixed(2)} m'
            : (follow.depthSupported ? 'LiDAR 等待深度' : '无 LiDAR 传感器'),
      DistanceControlMode.visualScale =>
        follow.box != null
            ? '框高 ${(follow.box!.height * 100).round()}% / 目标 ${(opts.targetBoxHeight * 100).round()}%'
            : '框高保持待检测',
      DistanceControlMode.continuous => '连续跟随（不停车）',
    };

    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  const NativeCameraPreview(),
                  if (follow.box != null)
                    CustomPaint(
                      painter: _TargetBoxPainter(
                        box: follow.box!,
                        active: follow.active,
                      ),
                    ),
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 10,
                    child: Row(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.62),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '目标：${follow.targetClass.label} · $distanceLabel · ${follow.detectorName} ${follow.lastProcessingMs.round()}ms',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.black.withValues(alpha: 0.68),
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: const Size(0, 32),
                          ),
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const CleanFollowCamScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.fullscreen, size: 18),
                          label: const Text(
                            '纯净拍摄',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Positioned(
                    bottom: 10,
                    left: 10,
                    right: 10,
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.62),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            follow.status,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            '${follow.targetState} · 门槛：${follow.gateReason} · ${chassis.lastCommand.wireFrame}',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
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
                                    onSelected: (_) => unawaited(
                                      follow.setTargetClass(target),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      ActionChip(
                        key: const Key('follow_target_search_button'),
                        avatar: const Icon(Icons.search, size: 16),
                        label: const Text('搜索'),
                        onPressed: () async {
                          final picked = await showFollowTargetPicker(
                            context,
                            current: follow.targetClass,
                          );
                          if (picked != null && context.mounted) {
                            await follow.setTargetClass(picked);
                          }
                        },
                      ),
                      IconButton(
                        tooltip: '距离与门槛设置',
                        onPressed: () => _openSettingsSheet(context),
                        icon: const Icon(Icons.tune),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        if (follow.depthSupported)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ChoiceChip(
                              label: const Text('LiDAR 测距停车'),
                              selected:
                                  opts.distanceMode ==
                                  DistanceControlMode.lidarMetric,
                              onSelected: (_) => unawaited(
                                follow.updateOptions(
                                  opts.copyWith(
                                    distanceMode:
                                        DistanceControlMode.lidarMetric,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: const Text('视觉框高保持'),
                            selected:
                                opts.distanceMode ==
                                DistanceControlMode.visualScale,
                            onSelected: (_) => unawaited(
                              follow.updateOptions(
                                opts.copyWith(
                                  distanceMode: DistanceControlMode.visualScale,
                                ),
                              ),
                            ),
                          ),
                        ),
                        ChoiceChip(
                          label: const Text('连续跟随'),
                          selected:
                              opts.distanceMode ==
                              DistanceControlMode.continuous,
                          onSelected: (_) => unawaited(
                            follow.updateOptions(
                              opts.copyWith(
                                distanceMode: DistanceControlMode.continuous,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: (follow.active || follow.pending)
                                ? OpenBeneTheme.danger
                                : OpenBeneTheme.brandSeed,
                            minimumSize: const Size(0, 44),
                          ),
                          onPressed: () {
                            if (follow.active || follow.pending) {
                              follow.stopFollowing();
                            } else {
                              follow.startFollowing(delayS: 3.0);
                            }
                          },
                          icon: Icon(
                            (follow.active || follow.pending)
                                ? Icons.stop
                                : Icons.play_arrow,
                          ),
                          label: Text(
                            follow.pending
                                ? '倒计时 ${follow.countdownSeconds ?? 0}s（点击取消）'
                                : (follow.active ? '停止跟随' : '开始跟随（3s）'),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  List<TargetClass> _visibleTargets(TargetClass current) {
    if (TargetClass.quickPresets.contains(current)) {
      return TargetClass.quickPresets;
    }
    return <TargetClass>[current, ...TargetClass.quickPresets];
  }

  void _openSettingsSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FollowSettingsSheet(),
    );
  }
}

class _FollowSettingsSheet extends StatelessWidget {
  const _FollowSettingsSheet();

  @override
  Widget build(BuildContext context) {
    final follow = context.watch<FollowController>();
    final opts = follow.options;

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '跟随距离与安全门槛',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                '已移除声呐保护（OpenBot 520 声呐读数不准确）。碰撞时短暂停车并自动恢复，无声呐保护。',
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              if (follow.depthSupported) ...[
                Text(
                  'LiDAR 停车距离：${opts.stopDistanceM.toStringAsFixed(2)} m',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                Slider(
                  value: opts.stopDistanceM,
                  min: 0.5,
                  max: 2.0,
                  divisions: 15,
                  onChanged: (v) => unawaited(
                    follow.updateOptions(opts.copyWith(stopDistanceM: v)),
                  ),
                ),
              ],
              Text(
                '视觉目标框高度：${(opts.targetBoxHeight * 100).round()}%（死区 ${(opts.heightDeadband * 100).round()}%）',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              Slider(
                value: opts.targetBoxHeight,
                min: 0.25,
                max: 0.75,
                divisions: 10,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(targetBoxHeight: v)),
                ),
              ),
              Slider(
                value: opts.heightDeadband,
                min: 0.05,
                max: 0.35,
                divisions: 6,
                label: '死区 ${(opts.heightDeadband * 100).round()}%',
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(heightDeadband: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('左右转向镜像'),
                subtitle: const Text('若小车朝反方向转向，请打开此项'),
                value: opts.mirrorSteering,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(mirrorSteering: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('置信度门槛（≥ 0.60）'),
                value: opts.confidenceFilter,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(confidenceFilter: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('单目标门槛（多目标停车）'),
                value: opts.requireSinglePerson,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(requireSinglePerson: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('3 帧稳定后跟随'),
                value: opts.requireStableTarget,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(requireStableTarget: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('防贴边误检'),
                value: opts.rejectEdgeBoxes,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(rejectEdgeBoxes: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('防目标跳变'),
                value: opts.rejectTargetJump,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(rejectTargetJump: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('反向转向等待 2 秒'),
                value: opts.pauseBeforeReversal,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(pauseBeforeReversal: v)),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('严格检测超时（0.35 秒）'),
                value: opts.strictDetectionTimeout,
                onChanged: (v) => unawaited(
                  follow.updateOptions(
                    opts.copyWith(strictDetectionTimeout: v),
                  ),
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('转向脉冲制动'),
                value: opts.pulseTurns,
                onChanged: (v) => unawaited(
                  follow.updateOptions(opts.copyWith(pulseTurns: v)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TargetBoxPainter extends CustomPainter {
  _TargetBoxPainter({required this.box, required this.active});

  final PersonBox box;
  final bool active;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCenter(
      center: Offset(box.centreX * size.width, box.centreY * size.height),
      width: box.width * size.width,
      height: box.height * size.height,
    );
    final paint = Paint()
      ..color = active ? const Color(0xFF10B981) : const Color(0xFFF59E0B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.0;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TargetBoxPainter oldDelegate) =>
      oldDelegate.box != box || oldDelegate.active != active;
}

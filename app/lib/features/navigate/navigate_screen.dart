import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/nav/map_model.dart';
import '../../core/nav/nav_controller.dart';
import '../../core/nav/pose2d.dart';
import '../../core/nav/router.dart';
import '../../core/vision/native_camera_preview.dart';

class NavigateScreen extends StatelessWidget {
  const NavigateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final nav = context.watch<NavController>();
    final map = nav.mapData;
    final status = nav.status;
    final rooms = nav.availableRoomNames;

    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: SizedBox(
            height: 220,
            child: Stack(
              fit: StackFit.expand,
              children: [
                const NativeCameraPreview(),
                Positioned(
                  top: 8,
                  left: 8,
                  right: 8,
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.62),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          nav.aligned
                              ? '已定位：${nav.lastMarkerId ?? "-"}（${nav.arFixes} 次）'
                              : (nav.trackingNormal ? '请对准地面 200mm 锚点贴纸' : '等待 AR 跟踪…'),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  bottom: 8,
                  left: 8,
                  right: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.66),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      status?.message ?? nav.currentGuidance,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (map != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${map.name} · ${nav.route?.totalDistanceM.toStringAsFixed(1) ?? "0.0"} m',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () => _showImportMapDialog(context),
                        icon: const Icon(Icons.upload_file, size: 16),
                        label: const Text('导入地图 JSON'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  SizedBox(
                    height: 170,
                    width: double.infinity,
                    child: CustomPaint(
                      painter: _FloorMapPainter(
                        mapData: map,
                        route: nav.route,
                        pose: nav.currentPose,
                        expectedMarkerId: status?.expectedMarkerId,
                      ),
                    ),
                  ),
                  if (nav.currentPose != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      '位姿 x=${nav.currentPose!.x.toStringAsFixed(2)}m '
                      'y=${nav.currentPose!.y.toStringAsFixed(2)}m '
                      'yaw=${nav.currentPose!.yawDeg.toStringAsFixed(0)}° · '
                      '剩余 ${status?.distanceRemainingM.toStringAsFixed(1) ?? "-"}m · '
                      '漂移 ${status?.driftM.toStringAsFixed(1) ?? "0.0"}m',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (rooms.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: rooms.contains(nav.selectedRoomName)
                        ? nav.selectedRoomName
                        : rooms.first,
                    decoration: const InputDecoration(labelText: '目的地房间'),
                    items: rooms
                        .map(
                          (name) =>
                              DropdownMenuItem(value: name, child: Text(name)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) nav.selectRoom(value);
                    },
                  ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('无底盘演练模式（Mock）'),
                  subtitle: Text(
                    nav.mockMode
                        ? '模拟输出 L=${nav.mockLeft.toStringAsFixed(2)} R=${nav.mockRight.toStringAsFixed(2)}（不驱动电机）'
                        : '直接通过 BLE / USB 驱动底盘（无声呐阻塞，仅碰撞急停）',
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: nav.mockMode,
                  onChanged: nav.setMockMode,
                ),
                if (nav.lastError != null) ...[
                  Text(
                    nav.lastError!,
                    style: const TextStyle(
                      color: OpenBeneTheme.danger,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: nav.armed
                              ? OpenBeneTheme.danger
                              : OpenBeneTheme.brandSeed,
                          minimumSize: const Size(0, 44),
                        ),
                        onPressed: () {
                          if (nav.armed) {
                            nav.stop();
                          } else {
                            nav.start();
                          }
                        },
                        icon: Icon(nav.armed ? Icons.stop : Icons.navigation),
                        label: Text(nav.armed ? '停止导航' : '开始导航'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 44),
                      ),
                      onPressed: nav.resetAlignment,
                      child: const Text('重置定位'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _showImportMapDialog(BuildContext context) async {
    final controller = TextEditingController();
    final nav = context.read<NavController>();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('导入自定义楼层地图 JSON'),
        content: TextField(
          controller: controller,
          maxLines: 8,
          decoration: const InputDecoration(
            hintText: '粘贴与 demo_floor.json 同结构的地图 JSON…',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                nav.loadMapJson(controller.text.trim());
              }
              Navigator.of(ctx).pop();
            },
            child: const Text('加载'),
          ),
        ],
      ),
    );
    controller.dispose();
  }
}

class _FloorMapPainter extends CustomPainter {
  _FloorMapPainter({
    required this.mapData,
    required this.route,
    required this.pose,
    required this.expectedMarkerId,
  });

  final MapData mapData;
  final NavRoute? route;
  final Pose2D? pose;
  final String? expectedMarkerId;

  @override
  void paint(Canvas canvas, Size size) {
    final bg = Paint()..color = const Color(0xFFF8FAFC);
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
      bg,
    );

    final pts = <Pose2D>[
      ...mapData.locations.map((l) => l.pose),
      ...mapData.markers.map((m) => m.pose),
      if (pose != null) pose!,
    ];
    if (pts.isEmpty) return;

    var minX = pts.first.x;
    var maxX = pts.first.x;
    var minY = pts.first.y;
    var maxY = pts.first.y;
    for (final p in pts) {
      if (p.x < minX) minX = p.x;
      if (p.x > maxX) maxX = p.x;
      if (p.y < minY) minY = p.y;
      if (p.y > maxY) maxY = p.y;
    }

    const pad = 24.0;
    final spanX = math.max(maxX - minX, 1.0);
    final spanY = math.max(maxY - minY, 1.0);
    final scale = math.min(
      (size.width - pad * 2) / spanX,
      (size.height - pad * 2) / spanY,
    );

    Offset toCanvas(Pose2D p) => Offset(
      pad + (p.x - minX) * scale,
      size.height - pad - (p.y - minY) * scale,
    );

    // Draw edges
    final edgePaint = Paint()
      ..color = Colors.grey.shade400
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    for (final edge in mapData.edges) {
      if (edge.path.length < 2) continue;
      final path = Path()..moveTo(toCanvas(edge.path.first).dx, toCanvas(edge.path.first).dy);
      for (final p in edge.path.skip(1)) {
        final o = toCanvas(p);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, edgePaint);
    }

    // Draw planned route
    final activeRoute = route;
    if (activeRoute != null && activeRoute.polyline.length >= 2) {
      final routePaint = Paint()
        ..color = OpenBeneTheme.brandSeed
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final path = Path()
        ..moveTo(
          toCanvas(activeRoute.polyline.first).dx,
          toCanvas(activeRoute.polyline.first).dy,
        );
      for (final p in activeRoute.polyline.skip(1)) {
        final o = toCanvas(p);
        path.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(path, routePaint);
    }

    // Draw markers
    for (final marker in mapData.markers) {
      final o = toCanvas(marker.pose);
      final isExpected = marker.id == expectedMarkerId;
      canvas.drawCircle(
        o,
        isExpected ? 7 : 5,
        Paint()
          ..color = isExpected ? OpenBeneTheme.warning : Colors.blueGrey.shade600,
      );
    }

    // Draw robot pose + heading arrow
    final p = pose;
    if (p != null) {
      final o = toCanvas(p);
      final tip = toCanvas(p.translated(forwardM: 0.7));
      canvas.drawLine(
        o,
        tip,
        Paint()
          ..color = OpenBeneTheme.danger
          ..strokeWidth = 3.0,
      );
      canvas.drawCircle(o, 6, Paint()..color = OpenBeneTheme.danger);
    }
  }

  @override
  bool shouldRepaint(covariant _FloorMapPainter oldDelegate) =>
      oldDelegate.pose != pose ||
      oldDelegate.route != route ||
      oldDelegate.expectedMarkerId != expectedMarkerId ||
      oldDelegate.mapData != mapData;
}

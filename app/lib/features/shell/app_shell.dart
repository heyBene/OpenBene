import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app/app_theme.dart';
import '../../core/chassis/chassis_controller.dart';
import '../../core/chassis/chassis_models.dart';
import '../../core/drive/drive_controller.dart';
import '../../core/nav/nav_controller.dart';
import '../../core/tracking/follow_controller.dart';
import '../drive/drive_screen.dart';
import '../follow/follow_screen.dart';
import '../hub/hub_screen.dart';
import '../navigate/navigate_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      context.read<DriveController>().stop();
      context.read<FollowController>().stopFollowing(reason: '应用切到后台，已停车');
      context.read<NavController>().stop();
      unawaited(context.read<ChassisController>().emergencyStop(reason: '后台保护停车'));
    }
  }

  Future<void> _switchTab(int index) async {
    if (index == _selectedIndex) return;
    final previous = _selectedIndex;
    final drive = context.read<DriveController>();
    final follow = context.read<FollowController>();
    final nav = context.read<NavController>();
    final chassis = context.read<ChassisController>();

    if (previous == 0) drive.releaseControl();
    if (previous == 1) await follow.leaveFollowView();
    if (previous == 2) await nav.leaveNavigateView();
    if (previous == 3) chassis.releaseOwner(ControlOwner.benchTest);

    if (!mounted) return;
    setState(() => _selectedIndex = index);

    if (index == 1) await follow.enterFollowView();
    if (index == 2) await nav.enterNavigateView();
  }

  @override
  Widget build(BuildContext context) {
    final body = switch (_selectedIndex) {
      0 => const DriveScreen(),
      1 => const FollowScreen(),
      2 => const NavigateScreen(),
      _ => const HubScreen(),
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            _PersistentStatusBar(
              onTapStatus: () => unawaited(_switchTab(3)),
            ),
            const Divider(height: 1, thickness: 1),
            Expanded(child: body),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) => unawaited(_switchTab(index)),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.sports_esports_outlined),
            selectedIcon: Icon(Icons.sports_esports),
            label: '驾驶',
          ),
          NavigationDestination(
            icon: Icon(Icons.center_focus_strong_outlined),
            selectedIcon: Icon(Icons.center_focus_strong),
            label: '跟随',
          ),
          NavigationDestination(
            icon: Icon(Icons.alt_route_outlined),
            selectedIcon: Icon(Icons.alt_route),
            label: '导航',
          ),
          NavigationDestination(
            icon: Icon(Icons.hub_outlined),
            selectedIcon: Icon(Icons.hub),
            label: '设备与传输',
          ),
        ],
      ),
    );
  }
}

class _PersistentStatusBar extends StatelessWidget {
  const _PersistentStatusBar({required this.onTapStatus});

  final VoidCallback onTapStatus;

  @override
  Widget build(BuildContext context) {
    final chassis = context.watch<ChassisController>();
    final voltage = chassis.telemetry.voltage;
    final statusLabel = chassis.isConnected
        ? '${chassis.connectedDeviceName ?? "OpenBot"}${voltage != null ? " · ${voltage.toStringAsFixed(1)}V" : ""}'
        : '底盘未连接';

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          InkWell(
            onTap: onTapStatus,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: chassis.hasBumperWarning
                    ? OpenBeneTheme.warning.withValues(alpha: 0.14)
                    : (chassis.isConnected
                          ? OpenBeneTheme.success.withValues(alpha: 0.12)
                          : Colors.grey.shade100),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: chassis.hasBumperWarning
                      ? OpenBeneTheme.warning.withValues(alpha: 0.5)
                      : (chassis.isConnected
                            ? OpenBeneTheme.success.withValues(alpha: 0.4)
                            : Colors.grey.shade300),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: chassis.hasBumperWarning
                          ? OpenBeneTheme.warning
                          : (chassis.isConnected
                                ? OpenBeneTheme.success
                                : Colors.grey),
                    ),
                  ),
                  const SizedBox(width: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 160),
                    child: Text(
                      chassis.hasBumperWarning ? '碰撞提示' : statusLabel,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: chassis.hasBumperWarning
                            ? OpenBeneTheme.warning
                            : Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: OpenBeneTheme.brandSeed.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              chassis.activeOwner.displayLabel,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: OpenBeneTheme.brandSeed,
              ),
            ),
          ),
          const Spacer(),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: OpenBeneTheme.danger,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: const Size(0, 34),
            ),
            onPressed: () {
              context.read<DriveController>().stop();
              context.read<FollowController>().stopFollowing(reason: '急停');
              context.read<NavController>().stop();
              unawaited(chassis.emergencyStop(reason: '用户急停'));
            },
            icon: const Icon(Icons.stop_circle_outlined, size: 18),
            label: const Text(
              '急停',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }
}

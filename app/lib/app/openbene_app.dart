import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/chassis/chassis_controller.dart';
import '../core/drive/drive_controller.dart';
import '../core/nav/nav_controller.dart';
import '../core/tracking/follow_controller.dart';
import '../core/vision/vision_bridge.dart';
import '../core/zenoh/zenoh_controller.dart';
import '../features/shell/app_shell.dart';
import 'app_theme.dart';

class OpenBeneApp extends StatefulWidget {
  const OpenBeneApp({
    super.key,
    this.autoInitialize = true,
  });

  final bool autoInitialize;

  @override
  State<OpenBeneApp> createState() => _OpenBeneAppState();
}

class _OpenBeneAppState extends State<OpenBeneApp> {
  late final ChassisController _chassis;
  late final VisionBridge _vision;
  late final DriveController _drive;
  late final FollowController _follow;
  late final NavController _nav;
  late final ZenohController _zenoh;

  @override
  void initState() {
    super.initState();
    _chassis = ChassisController();
    _vision = VisionBridge();
    _drive = DriveController(chassis: _chassis);
    _follow = FollowController(chassis: _chassis, vision: _vision);
    _nav = NavController(chassis: _chassis, vision: _vision);
    _zenoh = ZenohController(chassis: _chassis, vision: _vision);

    if (widget.autoInitialize) {
      unawaited(_bootstrap());
    }
  }

  Future<void> _bootstrap() async {
    await _chassis.loadSettings();
    await _vision.initialize();
    await _drive.initialize();
    await _follow.loadSettings();
    await _nav.loadBundledMap();
    await _zenoh.initialize();
  }

  @override
  void dispose() {
    _zenoh.dispose();
    _nav.dispose();
    _follow.dispose();
    _drive.dispose();
    _vision.dispose();
    _chassis.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _chassis),
        ChangeNotifierProvider.value(value: _vision),
        ChangeNotifierProvider.value(value: _drive),
        ChangeNotifierProvider.value(value: _follow),
        ChangeNotifierProvider.value(value: _nav),
        ChangeNotifierProvider.value(value: _zenoh),
      ],
      child: MaterialApp(
        title: 'OpenBene',
        debugShowCheckedModeBanner: false,
        theme: OpenBeneTheme.light(),
        home: const AppShell(),
      ),
    );
  }
}

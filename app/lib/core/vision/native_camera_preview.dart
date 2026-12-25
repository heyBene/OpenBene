import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'vision_bridge.dart';

/// Embeds the single native camera/AR PlatformView (`io.openbene.app/vision_preview`).
///
/// Uses Hybrid Composition on Android so nested `TextureView` (Camera2) and
/// `GLSurfaceView` (ARCore) receive real hardware surfaces reliably.
class NativeCameraPreview extends StatelessWidget {
  const NativeCameraPreview({super.key});

  static const String viewType = 'io.openbene.app/vision_preview';

  @override
  Widget build(BuildContext context) {
    final vision = _tryWatchVision(context);
    final Widget platformView;

    if (kIsWeb) {
      platformView = const _PreviewPlaceholder(label: '当前平台不支持原生相机预览');
    } else {
      platformView = switch (defaultTargetPlatform) {
        TargetPlatform.android => PlatformViewLink(
          viewType: viewType,
          surfaceFactory: (context, controller) => AndroidViewSurface(
            controller: controller as AndroidViewController,
            gestureRecognizers:
                const <Factory<OneSequenceGestureRecognizer>>{},
            hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          ),
          onCreatePlatformView: (params) {
            return PlatformViewsService.initExpensiveAndroidView(
                id: params.id,
                viewType: viewType,
                layoutDirection: TextDirection.ltr,
                creationParamsCodec: const StandardMessageCodec(),
                onFocus: () => params.onFocusChanged(true),
              )
              ..addOnPlatformViewCreatedListener(params.onPlatformViewCreated)
              ..create();
          },
        ),
        TargetPlatform.iOS => const UiKitView(
          viewType: viewType,
          layoutDirection: TextDirection.ltr,
          creationParamsCodec: StandardMessageCodec(),
        ),
        _ => const _PreviewPlaceholder(label: '真机 Android / iOS 显示相机与 AR 画面'),
      };
    }

    final showOverlay =
        vision != null &&
        (vision.cameraPermissionDenied || vision.lastError != null);

    return Stack(
      fit: StackFit.expand,
      children: [
        platformView,
        if (showOverlay) _CameraIssueOverlay(vision: vision),
      ],
    );
  }

  static VisionBridge? _tryWatchVision(BuildContext context) {
    try {
      return Provider.of<VisionBridge>(context);
    } on ProviderNotFoundException {
      return null;
    }
  }
}

class _CameraIssueOverlay extends StatelessWidget {
  const _CameraIssueOverlay({required this.vision});

  final VisionBridge vision;

  @override
  Widget build(BuildContext context) {
    final message =
        vision.lastError ??
        (vision.cameraPermissionDenied ? '需要相机权限才能打开预览与视觉识别' : '');
    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.78),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.no_photography_outlined,
                color: Colors.white70,
                size: 36,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  if (vision.cameraPermissionPermanentlyDenied)
                    FilledButton.icon(
                      onPressed: () => unawaited(vision.openSettings()),
                      icon: const Icon(Icons.settings, size: 16),
                      label: const Text('打开系统设置'),
                    ),
                  FilledButton.tonalIcon(
                    onPressed: () => unawaited(vision.retryCurrentMode()),
                    icon: const Icon(Icons.refresh, size: 16),
                    label: Text(
                      vision.cameraPermissionDenied ? '授予相机权限' : '重试打开相机',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewPlaceholder extends StatelessWidget {
  const _PreviewPlaceholder({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: const Color(0xFF101820),
      child: Center(
        child: Text(
          label,
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
      ),
    );
  }
}

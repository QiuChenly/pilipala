import 'dart:io';

import 'package:auto_orientation/auto_orientation.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// 横屏：Android/iOS 走传感器自动横屏，桌面端进入窗口全屏。
Future<void> landScape() async {
  dynamic document;
  try {
    if (kIsWeb) {
      await document.documentElement?.requestFullscreen();
    } else if (Platform.isAndroid || Platform.isIOS) {
      // await SystemChrome.setEnabledSystemUIMode(
      //   SystemUiMode.immersiveSticky,
      //   overlays: [],
      // );
      // await SystemChrome.setPreferredOrientations(
      //   [
      //     DeviceOrientation.landscapeLeft,
      //     DeviceOrientation.landscapeRight,
      //   ],
      // );
      await AutoOrientation.landscapeAutoMode(forceSensor: true);
    } else if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      await const MethodChannel('com.alexmercerind/media_kit_video')
          .invokeMethod(
        'Utils.EnterNativeFullscreen',
      );
    }
  } catch (exception, stacktrace) {
    debugPrint(exception.toString());
    debugPrint(stacktrace.toString());
  }
}

/// 竖屏：锁定为竖屏正向。
Future<void> verticalScreen() async {
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
}

/// 进入全屏显示：隐藏状态栏与导航栏并保持沉浸式（API19 生效的标志中
/// SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN 会让内容区扩展到状态栏以下）。
Future<void> enterFullScreen() async {
  // API19 移植：immersiveSticky 在 4.4 会同时设置 LAYOUT_FULLSCREEN |
  // LAYOUT_STABLE，隐藏动画期间顶部会先留出状态栏高度，状态栏 insets 仍会
  // 上报非零值；这里使用 manual 空 overlays 让引擎设置 FULLSCREEN |
  // IMMERSIVE_STICKY 等标志（不包含 LAYOUT_FULLSCREEN），内容区不再依赖状态栏占位
  if (Platform.isAndroid) {
    await SystemChrome.setEnabledSystemUIMode(
      SystemUiMode.manual,
      overlays: [],
    );
    return;
  }
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.immersiveSticky,
  );
}

/// 退出全屏显示：恢复状态栏与导航栏。
Future<void> exitFullScreen() async {
  dynamic document;
  try {
    if (kIsWeb) {
      document.exitFullscreen();
    } else if (Platform.isAndroid) {
      // API19 移植：4.4 不支持 edgeToEdge（引擎直接忽略，状态栏标志不会恢复）；
      // 统一走 manual 显示全部系统栏，修复全屏退出后状态栏/导航栏消失的问题
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.manual,
        overlays: SystemUiOverlay.values,
      );
      await SystemChrome.setPreferredOrientations([]);
    } else if (Platform.isIOS) {
      await SystemChrome.setEnabledSystemUIMode(
        SystemUiMode.edgeToEdge,
        overlays: SystemUiOverlay.values,
      );
      await SystemChrome.setPreferredOrientations([]);
    } else if (Platform.isMacOS || Platform.isWindows || Platform.isLinux) {
      await const MethodChannel('com.alexmercerind/media_kit_video')
          .invokeMethod(
        'Utils.ExitNativeFullscreen',
      );
    }
  } catch (exception, stacktrace) {
    debugPrint(exception.toString());
    debugPrint(stacktrace.toString());
  }
}

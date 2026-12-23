import 'package:flutter/material.dart';

/// 视频详情页全屏布局计算工具。
///
/// API19（Android 4.4）系统状态栏/导航栏与引擎 inset 链路上，MediaQuery.padding
/// 容易残留状态栏高度或各来源不一致（详见 fullscreen.dart 的全屏标志选择与
/// 详情页 view.dart 的 MediaQuery 清理）：
///   1. 页面 Scaffold 会按 padding.top 给高度为 0 的 AppBar 槽位留出空白，
///      把整个播放区域向下推（顶部固定间距）；
///   2. 若播放器按整屏高度布局而可用区域仍按 padding.top 缩小，画面底部会被裁掉。
/// 全屏布局统一使用这里的计算方式与 MediaQuery 清理逻辑，不再依赖状态栏 padding。
class VideoFullscreenLayout {
  const VideoFullscreenLayout._();

  /// 判断当前是否处于全屏布局：横屏或播放器已进入全屏。
  /// [orientation] 为当前界面方向，[isFullScreen] 为播放器全屏状态。
  static bool isFullscreenLayout({
    required Orientation orientation,
    required bool isFullScreen,
  }) {
    return orientation == Orientation.landscape || isFullScreen;
  }

  /// 按 16:9 计算非全屏竖屏下的视频默认高度。
  /// [width] 为当前窗口宽度。
  static double defaultVideoHeight(double width) {
    return width * 9 / 16;
  }

  /// 计算播放页 SliverAppBar 的展开高度。
  ///
  /// 全屏/横屏时严格等于当前窗口高度，不再减去 MediaQuery.padding.top
  /// （全屏时该值可能残留状态栏高度，会导致顶部固定间距）；非全屏时
  /// 使用竖屏 16:9 的默认视频高度。
  /// [orientation] 界面方向，[isFullScreen] 播放器全屏状态，[viewportHeight] 当前窗口高度，
  /// [defaultHeight] 非全屏竖屏的默认视频高度。
  static double expandedHeight({
    required Orientation orientation,
    required bool isFullScreen,
    required double viewportHeight,
    required double defaultHeight,
  }) {
    if (isFullscreenLayout(orientation: orientation, isFullScreen: isFullScreen)) {
      return viewportHeight;
    }
    return defaultHeight;
  }

  /// 计算 ExtendedNestedScrollView 固定的头部高度。
  ///
  /// 全屏/横屏时返回整个窗口高度，保证外层最大滚动距离为 0；非全屏时按
  /// 状态栏高度 + 工具栏高度 + 视频默认高度累加。
  /// [orientation] 界面方向，[isFullScreen] 播放器全屏状态，[viewportHeight] 当前窗口高度，
  /// [statusBarHeight] 缓存的状态栏高度，[toolbarHeight] 工具栏高度，[defaultHeight] 默认视频高度。
  static double pinnedHeaderHeight({
    required Orientation orientation,
    required bool isFullScreen,
    required double viewportHeight,
    required double statusBarHeight,
    required double toolbarHeight,
    required double defaultHeight,
  }) {
    if (isFullscreenLayout(orientation: orientation, isFullScreen: isFullScreen)) {
      return viewportHeight;
    }
    return statusBarHeight + toolbarHeight + defaultHeight;
  }

  /// 生成全屏布局使用的 MediaQueryData。
  ///
  /// 清除顶部、底部 padding 与 viewPadding（全屏时顶部可能残留状态栏高度；
  /// 底部避免刘海/导航栏占位挤压画面），保留左右 padding，
  /// 其余字段（size、viewInsets、textScaler 等）保持原值。
  /// [data] 为当前页面接收到的系统媒体查询数据。
  static MediaQueryData fullscreenMediaQuery(MediaQueryData data) {
    return data.copyWith(
      padding: data.padding.copyWith(top: 0, bottom: 0),
      viewPadding: data.viewPadding.copyWith(top: 0, bottom: 0),
    );
  }
}

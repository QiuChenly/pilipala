// API19 移植：视频详情页全屏布局单测
// 覆盖全屏高度计算与全屏 MediaQuery padding 清理逻辑，确认全屏时不再保留
// API19 残留的状态栏 padding，非全屏仍保持原布局参数；同时用 SliverAppBar
// 复现全屏页面结构，验证顶部没有固定间距。
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pilipala/pages/video/detail/widgets/fullscreen_layout.dart';

/// 构造 API19 全屏时引擎仍会上报的 MediaQueryData：顶部/底部有残留 padding。
MediaQueryData buildApi19MediaQuery() {
  const EdgeInsets padding = EdgeInsets.only(top: 25, bottom: 16, left: 3, right: 5);
  return const MediaQueryData(
    size: Size(360, 775),
    padding: padding,
    viewPadding: padding,
    viewInsets: EdgeInsets.only(bottom: 120),
    devicePixelRatio: 3,
  );
}

/// 组装与详情页一致的最小 Widget 树：Scaffold + 高度为 0 的占位 AppBar +
/// 可滚动区域内的 SliverAppBar。全屏时按详情页的做法用 MediaQuery 清除
/// 顶部/底部 padding，非全屏保留原始 padding。
Widget detailLikePage({
  required MediaQueryData mediaQuery,
  required Orientation orientation,
  required bool isFullScreen,
  required Key playerKey,
  required Key scaffoldKey,
}) {
  final double viewportHeight = mediaQuery.size.height;
  final double defaultHeight =
      VideoFullscreenLayout.defaultVideoHeight(mediaQuery.size.width);
  final double expandedHeight = VideoFullscreenLayout.expandedHeight(
    orientation: orientation,
    isFullScreen: isFullScreen,
    viewportHeight: viewportHeight,
    defaultHeight: defaultHeight,
  );
  final double pinnedHeight = VideoFullscreenLayout.pinnedHeaderHeight(
    orientation: orientation,
    isFullScreen: isFullScreen,
    viewportHeight: viewportHeight,
    statusBarHeight: mediaQuery.padding.top,
    toolbarHeight: kToolbarHeight,
    defaultHeight: defaultHeight,
  );
  final bool isFullscreenLayout = VideoFullscreenLayout.isFullscreenLayout(
    orientation: orientation,
    isFullScreen: isFullScreen,
  );
  final MediaQueryData pageMediaQuery = isFullscreenLayout
      ? VideoFullscreenLayout.fullscreenMediaQuery(mediaQuery)
      : mediaQuery;
  return MaterialApp(
    home: MediaQuery(
      data: pageMediaQuery,
      child: Scaffold(
        key: scaffoldKey,
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(0),
          child: AppBar(
            backgroundColor: Colors.black,
            elevation: 0,
            systemOverlayStyle: SystemUiOverlayStyle.light,
          ),
        ),
        body: CustomScrollView(
          slivers: <Widget>[
            SliverAppBar(
              pinned: true,
              expandedHeight: expandedHeight,
              flexibleSpace: FlexibleSpaceBar(
                background: SizedBox.expand(
                  key: playerKey,
                  child: const ColoredBox(color: Colors.black),
                ),
              ),
            ),
            SliverToBoxAdapter(child: SizedBox(height: pinnedHeight + 400)),
          ],
        ),
      ),
    ),
  );
}

void main() {
  // 验证是否进入全屏布局的判断：横屏或播放器处于全屏都算全屏布局
  test('横屏与全屏状态都判定为全屏布局，仅竖屏非全屏不是', () {
    expect(
      VideoFullscreenLayout.isFullscreenLayout(
        orientation: Orientation.portrait,
        isFullScreen: false,
      ),
      isFalse,
    );
    expect(
      VideoFullscreenLayout.isFullscreenLayout(
        orientation: Orientation.portrait,
        isFullScreen: true,
      ),
      isTrue,
    );
    expect(
      VideoFullscreenLayout.isFullscreenLayout(
        orientation: Orientation.landscape,
        isFullScreen: false,
      ),
      isTrue,
    );
  });

  // 验证默认竖屏 16:9 高度计算
  test('默认视频高度按宽度 16:9 计算', () {
    expect(VideoFullscreenLayout.defaultVideoHeight(360), closeTo(202.5, 0.001));
  });

  // 验证 SliverAppBar 展开高度：全屏等于窗口高度，不再减去残留 padding.top
  test('全屏/横屏展开高度等于窗口高度，非全屏使用默认视频高度', () {
    const double viewport = 775;
    const double defaultHeight = 202.5;
    expect(
      VideoFullscreenLayout.expandedHeight(
        orientation: Orientation.portrait,
        isFullScreen: true,
        viewportHeight: viewport,
        defaultHeight: defaultHeight,
      ),
      viewport,
    );
    expect(
      VideoFullscreenLayout.expandedHeight(
        orientation: Orientation.landscape,
        isFullScreen: false,
        viewportHeight: 360,
        defaultHeight: defaultHeight,
      ),
      360,
    );
    expect(
      VideoFullscreenLayout.expandedHeight(
        orientation: Orientation.portrait,
        isFullScreen: false,
        viewportHeight: viewport,
        defaultHeight: defaultHeight,
      ),
      defaultHeight,
    );
  });

  // 验证固定头部高度：全屏用窗口高度，非全屏为状态栏 + 工具栏 + 视频高度
  test('固定头部高度全屏等于窗口高度，非全屏累加状态栏与工具栏', () {
    expect(
      VideoFullscreenLayout.pinnedHeaderHeight(
        orientation: Orientation.portrait,
        isFullScreen: true,
        viewportHeight: 775,
        statusBarHeight: 25,
        toolbarHeight: kToolbarHeight,
        defaultHeight: 202.5,
      ),
      775,
    );
    const double expected = 25 + kToolbarHeight + 202.5;
    expect(
      VideoFullscreenLayout.pinnedHeaderHeight(
        orientation: Orientation.portrait,
        isFullScreen: false,
        viewportHeight: 775,
        statusBarHeight: 25,
        toolbarHeight: kToolbarHeight,
        defaultHeight: 202.5,
      ),
      expected,
    );
  });

  // 验证全屏 MediaQuery 清理：顶部/底部 padding 与 viewPadding 归零，其余字段保留
  test('全屏 MediaQuery 清除顶部底部 padding 与 viewPadding，保留左右和其他字段', () {
    final MediaQueryData raw = buildApi19MediaQuery();
    final MediaQueryData cleaned = VideoFullscreenLayout.fullscreenMediaQuery(raw);
    expect(cleaned.padding.top, 0);
    expect(cleaned.padding.bottom, 0);
    expect(cleaned.viewPadding.top, 0);
    expect(cleaned.viewPadding.bottom, 0);
    expect(cleaned.padding.left, 3);
    expect(cleaned.padding.right, 5);
    expect(cleaned.viewPadding.left, 3);
    expect(cleaned.viewPadding.right, 5);
    expect(cleaned.size, raw.size);
    expect(cleaned.viewInsets, raw.viewInsets);
    expect(cleaned.devicePixelRatio, raw.devicePixelRatio);
  });

  // 验证全屏竖屏（API19 padding 残留）时画面从 (0,0) 铺满窗口，底部不超出
  testWidgets('竖屏全屏在 API19 残留 padding 下画面铺满整屏且无顶部间距', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 775);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final MediaQueryData raw = buildApi19MediaQuery();
    final GlobalKey playerKey = GlobalKey();
    final Key scaffoldKey = GlobalKey();
    await tester.pumpWidget(
      detailLikePage(
        mediaQuery: raw,
        orientation: Orientation.portrait,
        isFullScreen: true,
        scaffoldKey: scaffoldKey,
        playerKey: playerKey,
      ),
    );
    await tester.pumpAndSettle();

    final Rect playerRect = tester.getRect(find.byKey(playerKey));
    expect(playerRect.top, 0);
    expect(playerRect.left, 0);
    expect(playerRect.width, 360);
    expect(playerRect.height, 775);
    expect(playerRect.bottom, lessThanOrEqualTo(775));
    expect(tester.takeException(), isNull);
  });

  // 验证全屏清理生效的前提：未清理时 SliverAppBar 会按残留 padding.top 多占顶部
  testWidgets('对照：未清理 padding 时 SliverAppBar 顶部会多出状态栏高度', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 775);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final MediaQueryData raw = buildApi19MediaQuery();
    final GlobalKey playerKey = GlobalKey();
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: raw,
          child: Scaffold(
            appBar: PreferredSize(
              preferredSize: const Size.fromHeight(0),
              child: AppBar(primary: true),
            ),
            body: CustomScrollView(
              slivers: <Widget>[
                SliverAppBar(
                  pinned: true,
                  expandedHeight: raw.size.height,
                  flexibleSpace: FlexibleSpaceBar(
                    background: SizedBox.expand(key: playerKey),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final Rect playerRect = tester.getRect(find.byKey(playerKey));
    expect(playerRect.top, greaterThan(0));
    expect(playerRect.top, 25);
    expect(playerRect.bottom, greaterThan(775));
  });

  // 验证非全屏竖屏仍保留 padding.top，画面高度保持 16:9
  testWidgets('非全屏竖屏保留状态栏 padding，画面高度仍为默认 16:9', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 775);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final MediaQueryData raw = buildApi19MediaQuery();
    final GlobalKey playerKey = GlobalKey();
    final Key scaffoldKey = GlobalKey();
    await tester.pumpWidget(
      detailLikePage(
        mediaQuery: raw,
        orientation: Orientation.portrait,
        isFullScreen: false,
        scaffoldKey: scaffoldKey,
        playerKey: playerKey,
      ),
    );
    await tester.pumpAndSettle();

    final Rect playerRect = tester.getRect(find.byKey(playerKey));
    expect(playerRect.top, 25);
    expect(playerRect.height, closeTo(202.5, 0.01));
    expect(playerRect.width, 360);
    expect(tester.takeException(), isNull);
  });

  // 验证横屏（旋转进入全屏布局）同样铺满整屏
  testWidgets('横屏全屏铺满整屏且无顶部间距', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(775, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final MediaQueryData raw = buildApi19MediaQuery().copyWith(
      size: const Size(775, 360),
      padding: const EdgeInsets.only(top: 16, bottom: 0, left: 0, right: 0),
      viewPadding: const EdgeInsets.only(top: 16, bottom: 0, left: 0, right: 0),
    );
    final GlobalKey playerKey = GlobalKey();
    final Key scaffoldKey = GlobalKey();
    await tester.pumpWidget(
      detailLikePage(
        mediaQuery: raw,
        orientation: Orientation.landscape,
        isFullScreen: false,
        scaffoldKey: scaffoldKey,
        playerKey: playerKey,
      ),
    );
    await tester.pumpAndSettle();

    final Rect playerRect = tester.getRect(find.byKey(playerKey));
    expect(playerRect.top, 0);
    expect(playerRect.height, 360);
    expect(playerRect.width, 775);
    expect(tester.takeException(), isNull);
  });
}

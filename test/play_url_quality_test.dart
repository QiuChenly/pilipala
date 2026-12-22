// API19 移植：视频流画质回退单测
// 覆盖未登录 try_look 场景下 wbi playurl 只返回 480P 时，可播高画质判定逻辑
import 'package:flutter_test/flutter_test.dart';
import 'package:pilipala/http/video.dart';
import 'package:pilipala/models/video/play/url.dart';

// 构造最小可解析的 PlayUrlModel（只含本用例关心的 dash.video 画质字段）
PlayUrlModel buildModel(List<int> ids) {
  return PlayUrlModel.fromJson(<String, dynamic>{
    'quality': 64,
    'accept_quality': [112, 80, 64, 32, 16],
    'dash': {
      'video': [
        for (final int id in ids)
          {
            'id': id,
            'baseUrl': 'https://example.com/$id.m4s',
            'backupUrl': ['https://example.com/$id-bk.m4s'],
            'codecs': 'avc1.640033',
            'width': 1920,
            'height': 1080,
            'frameRate': '25.000',
          }
      ],
      'audio': [],
    },
  });
}

void main() {
  test('wbi 接口只返回 480P/360P 时判定无高画质可播流', () {
    final PlayUrlModel model = buildModel([32, 16]);
    expect(VideoHttp.hasPlayableHighQuality(model), isFalse);
  });

  test('存在 720P 或 1080P DASH 流时判定有高画质可播流', () {
    expect(VideoHttp.hasPlayableHighQuality(buildModel([32, 64])), isTrue);
    expect(VideoHttp.hasPlayableHighQuality(buildModel([80, 64, 32])), isTrue);
  });

  test('空视频列表与无 dash（durl 流）判定无高画质可播流', () {
    expect(VideoHttp.hasPlayableHighQuality(buildModel([])), isFalse);
    final PlayUrlModel durlModel = PlayUrlModel.fromJson(<String, dynamic>{
      'quality': 32,
      'accept_quality': [32, 16],
    });
    expect(VideoHttp.hasPlayableHighQuality(durlModel), isFalse);
  });
}

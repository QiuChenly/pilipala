import 'package:pilipala/models/video/reply/item.dart';

import 'config.dart';
import 'page.dart';
import 'upper.dart';

class ReplyData {
  ReplyData({
    this.page,
    this.config,
    this.replies,
    this.topReplies,
    this.upper,
  });

  ReplyPage? page;
  ReplyConfig? config;
  late List<ReplyItemModel>? replies;
  late List<ReplyItemModel>? topReplies;
  ReplyUpper? upper;
  // API19 移植：新版 /x/v2/reply/main 游标分页信息，isEnd 表示已到最后一页，nextOffset 供请求下一页
  bool isEnd = false;
  String? nextOffset;

  ReplyData.fromJson(Map<String, dynamic> json) {
    // API19 移植：upper 可能为 null，提前取出 upmid 避免 json['upper']['mid'] 空指针
    final dynamic upmid = json['upper'] is Map ? json['upper']['mid'] : null;
    final dynamic rawPage = json['page'];
    final dynamic rawConfig = json['config'];
    page = ReplyPage.fromJson(rawPage is Map ? Map<String, dynamic>.from(rawPage) : null);
    config = ReplyConfig.fromJson(
        rawConfig is Map ? Map<String, dynamic>.from(rawConfig) : null);
    replies = json['replies'] != null
        ? json['replies']
            .map<ReplyItemModel>(
                (item) => ReplyItemModel.fromJson(item, upmid))
            .toList()
        : [];
    topReplies = json['top_replies'] != null
        ? json['top_replies']
            .map<ReplyItemModel>((item) =>
                ReplyItemModel.fromJson(item, upmid, isTopStatus: true))
            .toList()
        : [];
    // API19 移植：新版接口置顶评论只在 top_replies 与 top.upper 里，没有 upper.top，
    // 这里把 top.upper 补到 upper.top，控制器只认 upper.top 时也不会漏显示
    final Map<String, dynamic> upperJson = json['upper'] is Map
        ? Map<String, dynamic>.from(json['upper'])
        : <String, dynamic>{};
    if (upperJson['top'] == null &&
        json['top'] is Map &&
        (json['top'] as Map)['upper'] is Map) {
      upperJson['top'] = (json['top'] as Map)['upper'];
    }
    upper = ReplyUpper.fromJson(upperJson);
    if (topReplies!.isEmpty && upper?.top != null) {
      topReplies!.add(upper!.top!);
    }
    // API19 移植：解析新版游标分页，page 字段缺失时用 cursor.all_count 填充
    final dynamic cursor = json['cursor'];
    if (cursor is Map) {
      isEnd = cursor['is_end'] == true;
      final dynamic pagination = cursor['pagination_reply'];
      if (pagination is Map && pagination['next_offset'] != null) {
        nextOffset = pagination['next_offset'].toString();
      }
      if (json['page'] == null) {
        final dynamic allCount = cursor['all_count'];
        page!.count = allCount is int ? allCount : 0;
        page!.acount = allCount is int ? allCount : 0;
      }
    }
  }
}

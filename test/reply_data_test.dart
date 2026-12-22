// API19 移植：评论解析与容错单元测试
// 覆盖新版 /x/v2/reply/main（模式 2 最新）与旧版 /x/v2/reply 的 ReplyData 解析结果
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:pilipala/models/video/reply/data.dart';
import 'package:pilipala/models/video/reply/item.dart';
import 'package:pilipala/models/video/reply/member.dart';

// 读取本地夹具 JSON（相对当前测试工作目录），
// 夹具来自实际接口响应：新版评论、旧版评论、楼中楼评论
Map<String, dynamic> loadFixture(String name) {
  final String path = 'test/fixtures/$name';
  return jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  test('新版 /x/v2/reply/main 响应解析：置顶、评论、游标与总数', () {
    final Map<String, dynamic> raw = loadFixture('reply_main_m2.json');
    final ReplyData data = ReplyData.fromJson(raw);
    // 新版接口没有 page 字段，应从 cursor.all_count 映射出评论总数
    expect(data.page, isNotNull);
    expect(data.page!.count, raw['cursor']['all_count']);
    expect(data.page!.acount, raw['cursor']['all_count']);
    // 新版接口没有 upper.top，应从 top.upper 补齐置顶评论
    expect(data.upper, isNotNull);
    expect(data.upper!.top, isNotNull);
    expect(data.topReplies, isNotEmpty);
    expect(data.topReplies!.first.rpid, data.upper!.top!.rpid);
    expect(data.topReplies!.first.isTop, isTrue);
    expect(data.replies, isNotEmpty);
    expect(data.replies!.length, 19);
    // 游标分页字段
    expect(data.isEnd, isFalse);
    expect(data.nextOffset, raw['cursor']['pagination_reply']['next_offset']);
    // 置顶评论属于 UP 主
    expect(data.topReplies!.first.isUp, isTrue);
  });

  test('旧版 /x/v2/reply 响应解析：保留 page 与 upper.top', () {
    final Map<String, dynamic> raw = loadFixture('reply_legacy_s1.json');
    final ReplyData data = ReplyData.fromJson(raw);
    expect(data.page!.count, raw['page']['count']);
    expect(data.page!.acount, raw['page']['acount']);
    expect(data.upper!.top, isNotNull);
    expect(data.topReplies, isNotEmpty);
    expect(data.replies, isNotEmpty);
    // 旧接口没有 cursor，isEnd 默认 false、nextOffset 为空
    expect(data.isEnd, isFalse);
    expect(data.nextOffset, isNull);
  });

  test('楼中楼 /x/v2/reply/reply 响应解析', () {
    final Map<String, dynamic> raw = loadFixture('reply_sub.json');
    final ReplyData data = ReplyData.fromJson(raw);
    expect(data.page!.count, raw['page']['count']);
    expect(data.replies, isNotEmpty);
    expect(data.replies!.length, 20);
    expect(data.topReplies, isEmpty);
  });

  test('字段缺失时不抛异常：upper/config/page 为 null，空评论项', () {
    final ReplyData data = ReplyData.fromJson(<String, dynamic>{
      'upper': null,
      'config': null,
      'page': null,
      'replies': [
        {
          'rpid': 1,
          'member': null,
          'content': null,
          'up_action': null,
          'reply_control': null,
        }
      ],
      'top_replies': null,
    });
    expect(data.page, isNotNull);
    expect(data.upper, isNotNull);
    expect(data.upper!.top, isNull);
    expect(data.replies, hasLength(1));
    final ReplyItemModel item = data.replies!.first;
    expect(item.rpid, 1);
    expect(item.member, isNotNull);
    expect(item.content, isNotNull);
    expect(item.content!.message, '');
    expect(item.replyControl, isNotNull);
    expect(item.replyControl!.isShow, isFalse);
    expect(item.upAction, isNotNull);
    expect(item.isUp, isFalse);
  });

  test('官方认证字段拼写修正与空 level_info/pendant 兜底', () {
    final ReplyMember member = ReplyMember.fromJson(<String, dynamic>{
      'mid': '100',
      'uname': '测试',
      'official_verify': {'type': 0, 'desc': '认证'},
      'level_info': null,
      'pendant': null,
    });
    expect(member.officialVerify, isNotNull);
    expect(member.officialVerify!['type'], 0);
    expect(member.level, 0);
    expect(member.pendant, isNull);
  });

  test('reply_control 无数字与无冒号 location 不崩溃', () {
    final ReplyControl control = ReplyControl.fromJson(<String, dynamic>{
      'sub_reply_entry_text': '共回复',
      'location': '北京',
    });
    expect(control.isShow, isFalse);
    expect(control.location, '北京');
    final ReplyControl control2 = ReplyControl.fromJson(<String, dynamic>{
      'sub_reply_entry_text': '共12条回复',
      'location': 'IP属地：上海',
    });
    expect(control2.isShow, isTrue);
    expect(control2.location, '上海');
  });

  test('reply_control 空对象初始化字段齐全', () {
    final ReplyControl control = ReplyControl.fromJson(<String, dynamic>{});
    expect(control.isShow, isFalse);
    expect(control.upReply, isFalse);
    expect(control.location, '');
  });
}

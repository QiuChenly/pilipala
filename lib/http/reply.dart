import 'dart:convert';

import '../models/video/reply/data.dart';
import '../models/video/reply/emote.dart';
import '../utils/wbi_sign.dart';
import 'api.dart';
import 'init.dart';

class ReplyHttp {
  // API19 移植：视频评论走新版游标分页接口 /x/v2/reply/main
  // mode=2 最新评论、mode=3 热门评论；offset 为 null 表示第一页
  // 新版接口无 page 字段，cursor.all_count 在 ReplyData.fromJson 中映射为 page.count/acount
  static Future replyMainList({
    required int oid,
    required int mode,
    String? offset,
    int? ps,
  }) async {
    final Map<String, dynamic> params = {
      'oid': oid,
      'type': 1,
      'mode': mode,
      'plat': 1,
      'next': 0,
      'pagination_str': jsonEncode({'offset': offset ?? ''}),
      'ps': ps ?? 20,
      'web_location': 1315875,
    };
    Map signParams = await WbiSign().makSign(Map<String, dynamic>.from(params));
    final Map<String, dynamic> query = {
      ...params,
      'w_rid': signParams['w_rid'],
      'wts': signParams['wts'],
    };
    var res = await Request().get(Api.replyMain, data: query);
    if (res.data['code'] == 0 && res.data['data'] is Map) {
      return {
        'status': true,
        'data': ReplyData.fromJson(res.data['data']),
        'code': 200,
      };
    } else {
      return {
        'status': false,
        'date': [],
        'code': res.data['code'],
        'msg': res.data['message'],
        '_apiFailed': true,
      };
    }
  }

  // API19 移植：旧接口 /x/v2/reply 的 sort=0（最新）已失效返回空列表（page 全 0），
  // 统一把 0 映射为 1（可用），避免调用方继续用 sort=0 拿到静默空结果
  static Future replyList({
    required int oid,
    required int pageNum,
    required int type,
    int? ps,
    int sort = 1,
    String? offset,
  }) async {
    // API19 移植：视频评论（type=1）优先走新版接口，最新=2、热门=3（原 enum: time=0, like=1）
    if (type == 1) {
      final int mode = sort == 0 ? 2 : 3;
      final Map res = await replyMainList(
        oid: oid,
        mode: mode,
        offset: offset,
        ps: ps,
      );
      if (res['status'] == true) {
        return res;
      }
      // API19 移植：新版接口失败时回退旧接口，保证评论仍可显示
    }
    final int legacySort = sort == 0 ? 1 : sort;
    var res = await Request().get(Api.replyList, data: {
      'oid': oid,
      'pn': pageNum,
      'type': type,
      'sort': legacySort,
      'ps': ps ?? 20
    });
    if (res.data['code'] == 0 && res.data['data'] is Map) {
      return {
        'status': true,
        'data': ReplyData.fromJson(res.data['data']),
        'code': 200,
      };
    } else {
      return {
        'status': false,
        'date': [],
        'code': res.data['code'],
        'msg': res.data['message'],
      };
    }
  }

  static Future replyReplyList({
    required int oid,
    required String root,
    required int pageNum,
    required int type,
    int sort = 1,
  }) async {
    var res = await Request().get(Api.replyReplyList, data: {
      'oid': oid,
      'root': root,
      'pn': pageNum,
      'type': type,
      'sort': 1,
      'csrf': await Request.getCsrf(),
    });
    if (res.data['code'] == 0) {
      return {
        'status': true,
        'data': ReplyData.fromJson(res.data['data']),
      };
    } else {
      Map errMap = {
        -400: '请求错误',
        -404: '无此项',
        12002: '评论区已关闭',
        12009: '评论主体的type不合法',
      };
      return {
        'status': false,
        'date': [],
        'msg': errMap[res.data['code']] ?? '请求异常',
      };
    }
  }

  // 评论点赞
  static Future likeReply({
    required int type,
    required int oid,
    required int rpid,
    required int action,
  }) async {
    var res = await Request().post(
      Api.likeReply,
      data: {
        'type': type,
        'oid': oid,
        'rpid': rpid,
        'action': action,
        'csrf': await Request.getCsrf(),
      },
    );
    if (res.data['code'] == 0) {
      return {'status': true, 'data': res.data['data']};
    } else {
      return {
        'status': false,
        'date': [],
        'msg': res.data['message'],
      };
    }
  }

  static Future getEmoteList({String? business}) async {
    var res = await Request().get(Api.emojiList, data: {
      'business': business ?? 'reply',
      'web_location': '333.1245',
    });
    if (res.data['code'] == 0) {
      return {
        'status': true,
        'data': EmoteModelData.fromJson(res.data['data']),
      };
    } else {
      return {
        'status': false,
        'date': [],
        'msg': res.data['message'],
      };
    }
  }

  static Future replyDel({
    required int type, //replyType
    required int oid,
    required int rpid,
  }) async {
    var res = await Request().post(
      Api.replyDel,
      queryParameters: {
        'type': type, //type.index
        'oid': oid,
        'rpid': rpid,
        'csrf': await Request.getCsrf(),
      },
    );
    if (res.data['code'] == 0) {
      return {'status': true, 'msg': '删除成功'};
    } else {
      return {'status': false, 'msg': res.data['message']};
    }
  }
}

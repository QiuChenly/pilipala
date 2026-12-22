import 'content.dart';
import 'member.dart';

class ReplyItemModel {
  ReplyItemModel({
    this.rpid,
    this.oid,
    this.type,
    this.mid,
    this.root,
    this.parent,
    this.dialog,
    this.count,
    this.floor,
    this.state,
    this.fansgrade,
    this.attr,
    this.ctime,
    this.rpidStr,
    this.rootStr,
    this.parentStr,
    this.like,
    this.action,
    this.member,
    this.content,
    this.replies,
    this.assist,
    this.upAction,
    this.invisible,
    this.replyControl,
    this.isUp,
    this.isTop,
    this.cardLabel,
  });

  int? rpid;
  int? oid;
  int? type;
  int? mid;
  int? root;
  int? parent;
  int? dialog;
  int? count;
  int? floor;
  int? state;
  int? fansgrade;
  int? attr;
  int? ctime;
  String? rpidStr;
  String? rootStr;
  String? parentStr;
  int? like;
  int? action;
  ReplyMember? member;
  ReplyContent? content;
  List? replies;
  int? assist;
  UpAction? upAction;
  bool? invisible;
  ReplyControl? replyControl;
  bool? isUp;
  bool? isTop = false;
  List? cardLabel;

  ReplyItemModel.fromJson(Map<String, dynamic> json, upperMid,
      {isTopStatus = false}) {
    rpid = json['rpid'];
    oid = json['oid'];
    type = json['type'];
    mid = json['mid'];
    root = json['root'];
    parent = json['parent'];
    dialog = json['dialog'];
    count = json['count'];
    floor = json['floor'];
    state = json['state'];
    fansgrade = json['fansgrade'];
    attr = json['attr'];
    ctime = json['ctime'];
    rpidStr = json['rpid_str'];
    rootStr = json['root_str'];
    parentStr = json['parent_str'];
    like = json['like'];
    action = json['action'];
    // API19 移植：member / content / up_action 等字段做空值兜底，避免单个脏数据导致整个评论区崩
    member = json['member'] is Map
        ? ReplyMember.fromJson(json['member'])
        : ReplyMember(mid: '0', uname: '', avatar: '');
    content = json['content'] is Map
        ? ReplyContent.fromJson(json['content'])
        : ReplyContent(message: '', isText: true, atNameToMid: {}, members: [], emote: {}, jumpUrl: {}, pictures: [], vote: {}, richText: {}, topicsMeta: {});
    replies = json['replies'] != null
        ? json['replies']
            .map((item) => ReplyItemModel.fromJson(item, upperMid))
            .toList()
        : [];
    assist = json['assist'];
    upAction = json['up_action'] is Map
        ? UpAction.fromJson(json['up_action'])
        : UpAction(like: false, reply: false);
    invisible = json['invisible'] ?? false;
    replyControl = json['reply_control'] is Map
        ? ReplyControl.fromJson(json['reply_control'])
        : ReplyControl(upReply: false, isUpTop: false, upLike: false, isShow: false, entryText: '', titleText: '', time: '', location: '');
    isUp = upperMid != null && upperMid.toString() == member?.mid;
    isTop = isTopStatus;
    cardLabel = json['card_label'] != null
        ? json['card_label'].map((e) => e['text_content']).toList()
        : [];
  }
}

class UpAction {
  UpAction({this.like, this.reply});

  bool? like;
  bool? reply;

  UpAction.fromJson(Map<String, dynamic> json) {
    like = json['like'];
    reply = json['reply'];
  }
}

class ReplyControl {
  ReplyControl({
    this.upReply,
    this.isUpTop,
    this.upLike,
    this.isShow,
    this.entryText,
    this.titleText,
    this.time,
    this.location,
  });

  bool? upReply;
  bool? isUpTop;
  bool? upLike;
  bool? isShow;
  String? entryText;
  String? titleText;
  String? time;
  String? location;

  ReplyControl.fromJson(Map<String, dynamic> json) {
    upReply = json['up_reply'] ?? false;
    isUpTop = json['is_up_top'] ?? false;
    upLike = json['up_like'] ?? false;
    // API19 移植：sub_reply_entry_text 可能不含数字，原代码 regex.firstMatch(...)! 会强解包 null 崩溃
    if (json['sub_reply_entry_text'] != null) {
      final RegExp regex = RegExp(r"\d+");
      final RegExpMatch? match =
          regex.firstMatch(json['sub_reply_entry_text'] ?? '');
      isShow = match != null && int.parse(match.group(0)!) >= 3;
    } else {
      isShow = false;
    }

    entryText = json['sub_reply_entry_text'];
    titleText = json['sub_reply_title_text'];
    time = json['time_desc'];
    // API19 移植：location 字段可能不含全角冒号或分多段，原 split('：')[1] 越界崩溃
    location = '';
    if (json['location'] != null) {
      final List parts = json['location'].split('：');
      location = parts.length > 1 ? parts[1] : parts[0];
    }
  }
}

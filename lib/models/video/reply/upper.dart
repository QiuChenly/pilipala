import 'item.dart';

class ReplyUpper {
  ReplyUpper({
    this.mid,
    this.top,
  });

  int? mid;
  ReplyItemModel? top;

  // API19 移植：数据异常时 json 可能为 null，转成空对象避免后续 res['data'].upper.top 空指针
  ReplyUpper.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      mid = null;
      top = null;
      return;
    }
    mid = json['mid'];
    top = json['top'] != null
        ? ReplyItemModel.fromJson(json['top'], json['mid'])
        : null;
  }
}

class ReplyPage {
  ReplyPage({
    this.num,
    this.size,
    this.count,
    this.acount,
  });

  int? num;
  int? size;
  int? count;
  int? acount;

  // API19 移植：json 为 null（新版接口无 page 字段）时返回空对象，避免空指针异常
  ReplyPage.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      num = 0;
      size = 0;
      count = 0;
      acount = 0;
      return;
    }
    num = json['num'];
    size = json['size'];
    count = json['count'];
    acount = json['acount'];
  }
}

class ReplyConfig {
  ReplyConfig({
    this.showtopic,
    this.showUpFlag,
    this.readOnly,
  });

  int? showtopic;
  bool? showUpFlag;
  bool? readOnly;

  // API19 移植：json 为 null 时返回空对象，避免空指针异常
  ReplyConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return;
    }
    showtopic = json['showtopic'];
    showUpFlag = json['show_up_flag'];
    readOnly = json['read_only'];
  }
}

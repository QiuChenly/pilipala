import 'package:easy_debounce/easy_throttle.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:pilipala/http/reply.dart';
import 'package:pilipala/models/common/reply_sort_type.dart';
import 'package:pilipala/models/common/reply_type.dart';
import 'package:pilipala/models/video/reply/item.dart';
import 'package:pilipala/utils/feed_back.dart';
import 'package:pilipala/utils/storage.dart';

class VideoReplyController extends GetxController {
  VideoReplyController(
    this.aid,
    this.rpid,
    this.replyLevel,
  );
  // 视频aid 请求时使用的oid
  int? aid;
  // 层级 2为楼中楼
  String? replyLevel;
  // rpid 请求楼中楼回复
  String? rpid;
  RxList<ReplyItemModel> replyList = <ReplyItemModel>[].obs;
  // 当前页
  int currentPage = 0;
  // API19 移植：新版 /x/v2/reply/main 游标分页的下一页 offset（null 为第一页）
  String? nextOffset;
  // API19 移植：新版接口 is_end 标记，为 true 时不再加载更多
  bool isEnd = false;
  bool isLoadingMore = false;
  RxString noMore = ''.obs;
  int ps = 20;
  RxInt count = 0.obs;
  // 当前回复的回复
  ReplyItemModel? currentReplyItem;

  ReplySortType _sortType = ReplySortType.time;
  RxString sortTypeTitle = ReplySortType.time.titles.obs;
  RxString sortTypeLabel = ReplySortType.time.labels.obs;

  Box setting = GStrorage.setting;
  RxInt replyReqCode = 200.obs;

  @override
  void onInit() {
    super.onInit();
    int deaultReplySortIndex =
        setting.get(SettingBoxKey.replySortType, defaultValue: 0) as int;
    if (deaultReplySortIndex == 2) {
      setting.put(SettingBoxKey.replySortType, 0);
      deaultReplySortIndex = 0;
    }
    if (deaultReplySortIndex < 0 ||
        deaultReplySortIndex >= ReplySortType.values.length) {
      deaultReplySortIndex = 0;
    }
    _sortType = ReplySortType.values[deaultReplySortIndex];
    sortTypeTitle.value = _sortType.titles;
    sortTypeLabel.value = _sortType.labels;
  }

  Future queryReplyList({type = 'init'}) async {
    if (isLoadingMore) {
      return;
    }
    isLoadingMore = true;
    if (type == 'init') {
      currentPage = 0;
      // API19 移植：重新初始化时重置新版游标分页状态
      nextOffset = null;
      isEnd = false;
      noMore.value = '';
    }
    if (noMore.value == '没有更多了') {
      isLoadingMore = false;
      return;
    }
    final res = await ReplyHttp.replyList(
      oid: aid!,
      pageNum: currentPage + 1,
      ps: ps,
      type: ReplyType.video.index,
      sort: _sortType.index,
      offset: nextOffset,
    );
    if (res['status']) {
      final List<ReplyItemModel> replies =
          List<ReplyItemModel>.from(res['data'].replies ?? []);
      // API19 移植：记录新版接口游标与是否结束，旧接口时 isEnd 保持 false 走原分页逻辑
      nextOffset = res['data'].nextOffset;
      isEnd = res['data'].isEnd == true;
      if (replies.isNotEmpty) {
        noMore.value = '加载中...';

        /// 第一页回复数小于20
        if (currentPage == 0 && replies.length < 18) {
          noMore.value = '没有更多了';
        }
        currentPage++;

        if (replyList.length == res['data'].page.acount) {
          noMore.value = '没有更多了';
        }
        // API19 移植：新版接口 is_end 为 true 或没有下一页 offset 时标记没有更多
        if (isEnd || nextOffset == null || nextOffset!.isEmpty) {
          noMore.value = '没有更多了';
        }
      } else {
        // 未登录状态replies可能返回null
        noMore.value = currentPage == 0 ? '还没有评论' : '没有更多了';
      }
      if (type == 'init') {
        // 添加置顶回复
        final ReplyItemModel? upperTop = res['data'].upper?.top;
        if (upperTop != null) {
          final bool flag = res['data'].topReplies.any((ReplyItemModel reply) =>
              reply.rpid == upperTop.rpid) as bool;
          if (!flag) {
            replies.insert(0, upperTop);
          }
        }
        replies.insertAll(0, res['data'].topReplies);
        count.value = res['data'].page.count ?? 0;
        replyList.value = replies;
      } else {
        // API19 移植：旧接口分页可能重复返回置顶评论，按 rpid 去重避免列表出现重复项
        final Set<int> exists = replyList
            .where((item) => item.rpid != null)
            .map((item) => item.rpid!)
            .toSet();
        replyList.addAll(replies.where(
            (item) => item.rpid == null || !exists.contains(item.rpid)));
      }
    }
    replyReqCode.value = res['code'] ?? 200;
    isLoadingMore = false;
    return res;
  }

  // 上拉加载
  Future onLoad() async {
    queryReplyList(type: 'onLoad');
  }

  // 排序搜索评论
  queryBySort() {
    EasyThrottle.throttle('queryBySort', const Duration(seconds: 1), () {
      feedBack();
      switch (_sortType) {
        case ReplySortType.time:
          _sortType = ReplySortType.like;
          break;
        case ReplySortType.like:
          _sortType = ReplySortType.time;
          break;
        default:
      }
      sortTypeTitle.value = _sortType.titles;
      sortTypeLabel.value = _sortType.labels;
      currentPage = 0;
      // API19 移植：切换排序时重置新版游标分页状态，从第一页重新拉取
      nextOffset = null;
      isEnd = false;
      noMore.value = '';
      replyList.clear();
      queryReplyList(type: 'init');
    });
  }
}

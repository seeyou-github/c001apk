import '../../../logic/model/feed/datum.dart';
import '../../../logic/network/network_repo.dart';
import '../../../logic/state/loading_state.dart';
import '../../../pages/common/common_controller.dart';
import '../../../pages/home/home_page.dart' show TabType;
import '../../../utils/extensions.dart';
import '../../../utils/storage_util.dart';
import '../../../utils/utils.dart';

class HomeFeedController extends CommonController {
  HomeFeedController({
    required this.tabType,
    required this.installTime,
    this.url,
    this.title,
    this.followType,
  });

  final TabType tabType;
  final String installTime;
  int firstLaunch = 1;
  String? url;
  String? title;
  int? followType;

  /// V11_FIND_COOLPIC 未下发 configCard 时的默认酷图列表地址。
  static const String _coolPicDefaultContentUrl =
      '/feed/coolPictureList?dataListType=staggered_new';

  String? _coolPicContentUrl;
  List<Datum> _coolPicHeaders = const [];

  @override
  void onReset() {
    super.onReset();
    if (tabType == TabType.FOLLOW) {
      int followType = GStorage.followType;
      if (this.followType != followType) {
        this.followType = followType;
        url = Utils.getFollowUrl(followType);
        title = Utils.getFollowTitle(followType);
      }
    }
  }

  @override
  Future<LoadingState> customGetData() async {
    if (tabType == TabType.FEED) {
      return NetworkRepo.getHomeFeed(
        page: page,
        firstLaunch: firstLaunch,
        installTime: installTime,
        firstItem: firstItem,
        lastItem: lastItem,
      );
    }
    if (tabType == TabType.COOLPIC) {
      return _getCoolPicData();
    }
    return NetworkRepo.getDataList(
      url: url!,
      title: title!,
      subTitle: '',
      firstItem: firstItem,
      lastItem: lastItem,
      page: page,
    );
  }

  /// COOLPIC 页（V11_FIND_COOLPIC）只返回头部卡片（分类标签、二级分类入口），
  /// 真正的图片动态列表地址在其 configCard 的 extraDataArr.url 中，
  /// 需要按该地址再请求一页内容列表拼在头部卡片之后，否则页面只剩头部卡片和 END。
  Future<LoadingState> _getCoolPicData() async {
    if (page == 1) {
      _coolPicContentUrl = null;
      _coolPicHeaders = const [];
      final headerState = await NetworkRepo.getDataList(
        url: url!,
        title: title!,
        subTitle: '',
        firstItem: null,
        lastItem: null,
        page: 1,
        inCluldeConfigCard: true,
      );
      if (headerState is! Success) {
        return headerState;
      }
      final headerList = headerState.response as List<Datum>;
      String? contentUrl;
      final headers = <Datum>[];
      for (final item in headerList) {
        if (item.entityTemplate == 'configCard') {
          final itemUrl = item.extraDataArr?.url;
          if (!itemUrl.isNullOrEmpty) {
            contentUrl = itemUrl;
          }
        } else {
          headers.add(item);
        }
      }
      _coolPicContentUrl = contentUrl ?? _coolPicDefaultContentUrl;
      _coolPicHeaders = headers;
    }

    // 头部卡片的 id 为 null，CommonController 会把 firstItem 记成字符串 "null"，
    // 这里过滤掉，避免后续分页携带无效游标。
    final contentState = await NetworkRepo.getDataList(
      url: _coolPicContentUrl ?? _coolPicDefaultContentUrl,
      title: title!,
      subTitle: '',
      firstItem: firstItem == 'null' ? null : firstItem,
      lastItem: lastItem == 'null' ? null : lastItem,
      page: page,
    );
    if (page == 1 && _coolPicHeaders.isNotEmpty) {
      if (contentState is Success) {
        final content = contentState.response as List<Datum>;
        return LoadingState.success([..._coolPicHeaders, ...content]);
      }
      if (contentState is Empty) {
        return LoadingState.success(_coolPicHeaders);
      }
    }
    return contentState;
  }

  @override
  void onInit() {
    super.onInit();
    onGetData();
  }
}

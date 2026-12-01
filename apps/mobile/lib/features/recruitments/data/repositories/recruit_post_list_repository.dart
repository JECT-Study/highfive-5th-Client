import '../../../../core/error/app_exception.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_filter.dart';
import '../../models/recruit_post_summary.dart';
import '../dto/recruit_post_error_dto.dart';
import '../services/recruit_post_service.dart';

/// 공고 목록 한 페이지. `hasNext`가 false면 더 불러오지 않는다.
/// `totalCount`는 조건에 맞는 공고 전체 수.
typedef RecruitPostPage = ({
  List<RecruitPostSummary> items,
  bool hasNext,
  int totalCount,
});

/// 팀 모집 탭 공고 목록·찜 계약. 실패는 [RecruitPostFailure]로 던진다.
abstract interface class RecruitPostListRepository {
  /// [filter] 조건의 [page]번째 페이지(1부터).
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  });

  /// 공연 지역 선택지. 한 번 받으면 앱이 켜져 있는 동안 다시 묻지 않는다.
  Future<List<RecruitRegion>> fetchRegions();

  /// [favorite]이면 찜하고 아니면 푼다. 서버는 같은 요청을 여러 번 받아도 같다.
  Future<void> setFavorite(int recruitPostId, {required bool favorite});
}

/// 실서버 `GET /api/v1/recruit-posts`·`PUT|DELETE .../favorite`·`GET /api/v1/codes`.
class RemoteRecruitPostListRepository implements RecruitPostListRepository {
  RemoteRecruitPostListRepository(this._service);

  final RecruitPostService _service;

  /// 한 번에 받는 카드 수. 서버 기본은 10이라 한 화면을 넘게 받는다.
  static const pageSize = 20;

  /// 서버 검색어 최대 길이.
  static const keywordMaxLength = 50;

  List<RecruitRegion>? _regions;

  @override
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  }) async {
    final keyword = filter.keyword.trim();
    try {
      final dto = await _service.fetchList(
        region: filter.region?.code,
        genres: [for (final genre in filter.genres) genre.code],
        careerLevels: [for (final level in filter.careerLevels) level.code],
        keyword: keyword.length > keywordMaxLength
            ? keyword.substring(0, keywordMaxLength)
            : keyword,
        hideClosed: filter.hideClosed,
        page: page,
        size: pageSize,
      );
      return dto.toModel();
    } on RecruitPostErrorDto catch (error) {
      throw RecruitPostFailure(RecruitPostFailureReason.failed, cause: error);
    }
  }

  @override
  Future<List<RecruitRegion>> fetchRegions() async {
    final cached = _regions;
    if (cached != null) return cached;
    try {
      final regions = [
        for (final region in await _service.fetchRegions())
          RecruitRegion(code: region.code, name: region.name),
      ];
      // 빈 목록은 담아 두지 않아 다음에 다시 묻는다.
      if (regions.isNotEmpty) _regions = regions;
      return regions;
    } on RecruitPostErrorDto catch (error) {
      throw RecruitPostFailure(RecruitPostFailureReason.failed, cause: error);
    }
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async {
    try {
      favorite
          ? await _service.addFavorite(recruitPostId)
          : await _service.removeFavorite(recruitPostId);
    } on RecruitPostErrorDto catch (error) {
      throw RecruitPostFailure(switch (error.error) {
        ApiException(code: 'RECRUIT_001') =>
          RecruitPostFailureReason.postMissing,
        _ => RecruitPostFailureReason.failed,
      }, cause: error);
    }
  }
}

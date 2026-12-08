import '../../../../core/error/app_exception.dart';
import '../../models/recruit_post_failure.dart';
import '../dto/recruit_post_error_dto.dart';
import '../services/recruit_post_service.dart';
import 'recruit_post_list_repository.dart';

/// 저장한(찜한) 공고 목록 계약 (기능명세서 18). 실패는 [RecruitPostFailure]로 던진다.
abstract interface class RecruitFavoriteRepository {
  /// 한 번에 받는 카드 수. ViewModel이 다음에 읽을 페이지를 셀 때도 쓴다.
  static const pageSize = 20;

  /// 찜한 공고의 [page]번째 페이지(1부터), 최근 찜 순. 마감 공고는 남고 삭제된 공고는 빠진다.
  Future<RecruitPostPage> fetchFavorites({required int page});

  /// [favorite]이면 찜하고 아니면 푼다. 같은 요청을 여러 번 받아도 같다.
  Future<void> setFavorite(int recruitPostId, {required bool favorite});
}

/// 실서버 `GET /api/v1/users/me/recruit-post-favorites`·`PUT|DELETE .../favorite`.
class RemoteRecruitFavoriteRepository implements RecruitFavoriteRepository {
  RemoteRecruitFavoriteRepository(this._service);

  final RecruitPostService _service;

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) async {
    try {
      final dto = await _service.fetchFavorites(
        page: page,
        size: RecruitFavoriteRepository.pageSize,
      );
      return dto.toModel();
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

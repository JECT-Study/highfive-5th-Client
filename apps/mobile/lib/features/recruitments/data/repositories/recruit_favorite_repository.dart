import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_options.dart';
import '../../models/recruit_post_summary.dart';

/// 저장한(찜한) 공고 목록 계약 (기능명세서 18). 실패는 [RecruitPostFailure]로 던진다.
///
/// 서버에 찜 목록 API가 아직 없어 [UnavailableRecruitFavoriteRepository]가 기본이다.
abstract interface class RecruitFavoriteRepository {
  /// 찜한 공고, 최근 찜 순. 마감 공고는 남고 삭제된 공고는 빠진다.
  Future<List<RecruitPostSummary>> fetchFavorites();

  /// [favorite]이면 찜하고 아니면 푼다. 같은 요청을 여러 번 받아도 같다.
  Future<void> setFavorite(int recruitPostId, {required bool favorite});
}

/// 찜 목록 API가 생기기 전 기본 구현. 목록은 읽기 실패로 알린다.
class UnavailableRecruitFavoriteRepository
    implements RecruitFavoriteRepository {
  @override
  Future<List<RecruitPostSummary>> fetchFavorites() async =>
      throw const RecruitPostFailure(RecruitPostFailureReason.failed);

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async =>
      throw const RecruitPostFailure(RecruitPostFailureReason.failed);
}

/// dev + `--dart-define=MOCK_CONCERT=true` 전용 메모리 구현 (Figma 1439:10778 예시 공고).
/// 합성 ID가 실제 서버로 나가지 않도록 기본 앱에는 등록하지 않는다 (`app/di.dart`).
class FakeRecruitFavoriteRepository implements RecruitFavoriteRepository {
  FakeRecruitFavoriteRepository({List<RecruitPostSummary>? posts})
    : _posts = [...posts ?? samples()];

  final List<RecruitPostSummary> _posts;

  /// 찜을 푼 공고. 다시 찜하면 맨 앞(최근 찜)으로 돌아온다.
  final _removed = <int, RecruitPostSummary>{};

  static const _delay = Duration(milliseconds: 300);

  @override
  Future<List<RecruitPostSummary>> fetchFavorites() async {
    await Future<void>.delayed(_delay);
    return List.unmodifiable(_posts);
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async {
    await Future<void>.delayed(_delay);
    if (favorite) {
      final post = _removed.remove(recruitPostId);
      if (post != null) _posts.insert(0, post);
    } else {
      final index = _posts.indexWhere(
        (post) => post.recruitPostId == recruitPostId,
      );
      if (index < 0) return;
      _removed[recruitPostId] = _posts.removeAt(index);
    }
  }

  /// Figma 예시: 마감 공고 하나, D-10 공고 둘.
  /// 목업 공고라 ID는 음수다(서버 공고는 양수). 공고 상세가 서버로 보내지 않는다 (#56, `DevMockRecruitPostIds`).
  static List<RecruitPostSummary> samples({DateTime? today}) {
    final now = today ?? DateTime.now();
    final inTenDays = DateTime(now.year, now.month, now.day + 10);
    RecruitPostSummary post(
      int id,
      String title, {
      bool closed = false,
      List<RecruitGenre> genres = const [RecruitGenre.rock, RecruitGenre.pop],
    }) => RecruitPostSummary(
      recruitPostId: id,
      title: title,
      posterImageUrl: null,
      genres: genres,
      region: '서울 마포구',
      closed: closed,
      deadline: closed ? null : inTenDays,
      careerLevel: RecruitCareerLevel.oneToThreeYears,
      joinedTeamCount: 1,
      recruitTeamCount: 3,
      favorite: true,
    );
    return [
      post(-990201, '오합지졸2', closed: true),
      post(-990202, 'Band 104'),
      post(-990203, '젝트', genres: const [RecruitGenre.etc, RecruitGenre.jazz]),
    ];
  }
}

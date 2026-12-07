import 'package:highfive/features/recruitments/data/repositories/recruit_favorite_repository.dart';
import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_post_options.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';

/// 네트워크 없이 메모리로 찜 목록을 흉내 낸다. 서버처럼 [RecruitFavoriteRepository.pageSize]씩 나눠 준다.
class FakeRecruitFavoriteRepository implements RecruitFavoriteRepository {
  FakeRecruitFavoriteRepository({List<RecruitPostSummary>? posts})
    : _posts = [...posts ?? samples()];

  final List<RecruitPostSummary> _posts;

  /// 찜을 푼 공고. 다시 찜하면 맨 앞(최근 찜)으로 돌아온다.
  final _removed = <int, RecruitPostSummary>{};

  @override
  Future<RecruitPostPage> fetchFavorites({required int page}) async {
    const size = RecruitFavoriteRepository.pageSize;
    final start = (page - 1) * size;
    return (
      items: _posts.skip(start).take(size).toList(),
      hasNext: start + size < _posts.length,
      totalCount: _posts.length,
    );
  }

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async {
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

  /// Figma 1439:10778 예시: 마감 공고 하나, D-10 공고 둘.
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

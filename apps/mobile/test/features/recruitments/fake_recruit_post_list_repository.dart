import 'package:highfive/features/recruitments/data/repositories/recruit_post_list_repository.dart';
import 'package:highfive/features/recruitments/models/recruit_band_summary.dart';
import 'package:highfive/features/recruitments/models/recruit_post_filter.dart';
import 'package:highfive/features/recruitments/models/recruit_post_summary.dart';

/// 네트워크 없이 정해진 공고를 돌려주는 목록 저장소. 팀 모집 탭을 띄우는 앱·라우터 테스트가 쓴다.
class FakeRecruitPostListRepository implements RecruitPostListRepository {
  FakeRecruitPostListRepository({
    this.posts = const [],
    this.bands = const [],
    this.regions = const [],
  });

  final List<RecruitPostSummary> posts;
  final List<RecruitBandSummary> bands;
  final List<RecruitRegion> regions;
  final requests = <({RecruitPostFilter filter, int page})>[];
  final bandRequests = <({RecruitPostFilter filter, int page})>[];
  final favorites = <({int id, bool favorite})>[];

  @override
  Future<RecruitPostPage> fetchPage(
    RecruitPostFilter filter, {
    required int page,
  }) async {
    requests.add((filter: filter, page: page));
    return (
      items: page == 1 ? posts : const <RecruitPostSummary>[],
      hasNext: false,
      totalCount: posts.length,
    );
  }

  @override
  Future<RecruitBandPage> fetchBandPage(
    RecruitPostFilter filter, {
    required int page,
  }) async {
    bandRequests.add((filter: filter, page: page));
    return (
      items: page == 1 ? bands : const <RecruitBandSummary>[],
      hasNext: false,
      totalCount: bands.length,
    );
  }

  @override
  Future<List<RecruitRegion>> fetchRegions() async => regions;

  @override
  Future<void> setFavorite(int recruitPostId, {required bool favorite}) async =>
      favorites.add((id: recruitPostId, favorite: favorite));
}

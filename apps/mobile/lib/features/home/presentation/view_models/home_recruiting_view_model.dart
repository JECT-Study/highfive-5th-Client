import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../recruitments/models/recruit_post_filter.dart';
import '../../../recruitments/models/recruit_post_summary.dart';
import '../providers/home_providers.dart';

/// 홈 `지금 팀을 모집 중인 공연` 상태.
enum HomeRecruitingStatus {
  /// 첫 페이지를 읽는 중.
  loading,

  /// 읽었다. [HomeRecruitingState.posts]가 비면 섹션을 숨긴다.
  ready,

  /// 읽지 못했다. 홈은 오류 대신 섹션을 숨긴다.
  failed,
}

/// 홈 `지금 팀을 모집 중인 공연` 화면 상태.
class HomeRecruitingState {
  const HomeRecruitingState({
    this.status = HomeRecruitingStatus.loading,
    this.posts = const [],
  });

  final HomeRecruitingStatus status;

  /// 모집 중인 공고. 가로 카드로 보인다.
  final List<RecruitPostSummary> posts;

  /// 섹션을 그릴지. 읽는 중·실패·빈 목록이면 숨긴다(명세: 공고가 없으면 섹션 숨김).
  bool get visible => status == HomeRecruitingStatus.ready && posts.isNotEmpty;
}

/// 홈 모집 중 공고. 홈을 떠나면(로그아웃 포함) 버리고 늦은 응답은 반영하지 않는다.
final homeRecruitingProvider =
    NotifierProvider.autoDispose<HomeRecruitingViewModel, HomeRecruitingState>(
      HomeRecruitingViewModel.new,
      dependencies: [homeRecruitPostRepositoryProvider],
    );

/// 모집 중인 최신 공고 첫 페이지를 읽는다.
class HomeRecruitingViewModel extends Notifier<HomeRecruitingState> {
  /// 홈에 보이는 카드 최대 수. 나머지는 `전체 보기`(팀 모집 탭)에서 본다.
  static const maxPosts = 10;

  /// 마감 공고는 빼고 조건 없이 최신순.
  static const _filter = RecruitPostFilter(hideClosed: true);

  /// 요청 번호. 다시 읽으면 올라가고, 이전 번호의 응답은 버린다.
  int _request = 0;

  @override
  HomeRecruitingState build() {
    Future.microtask(refresh);
    return const HomeRecruitingState();
  }

  /// 처음부터 다시 읽는다. 읽는 동안 지금 카드는 그대로 둔다.
  Future<void> refresh() async {
    final request = ++_request;
    try {
      final page = await ref
          .read(homeRecruitPostRepositoryProvider)
          .fetchPage(_filter, page: 1);
      if (!ref.mounted || request != _request) return;
      state = HomeRecruitingState(
        status: HomeRecruitingStatus.ready,
        // 서버가 마감을 빼도 읽는 사이 마감된 공고가 섞일 수 있어 한 번 더 거른다.
        posts: [
          for (final post in page.items)
            if (!post.closed) post,
        ].take(maxPosts).toList(),
      );
    } catch (error) {
      if (!ref.mounted || request != _request) return;
      if (kDebugMode) debugPrint('[HomeRecruiting] 공고 실패: $error');
      // 이미 보이던 카드가 있으면 남긴다. 처음부터 실패면 섹션을 숨긴다.
      if (state.status != HomeRecruitingStatus.ready) {
        state = const HomeRecruitingState(status: HomeRecruitingStatus.failed);
      }
    }
  }
}

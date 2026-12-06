import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/error/app_exception.dart';
import '../../../performances/data/repositories/concert_repository.dart';
import '../../../performances/models/concert_detail.dart';
import '../../../performances/models/concert_edit_form.dart';
import '../../data/repositories/recruit_favorite_repository.dart';
import '../../data/repositories/recruit_post_list_repository.dart';
import '../../data/repositories/recruit_post_repository.dart';
import '../../models/recruit_post_editable.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_filter.dart';

/// 모집 공고 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final recruitPostRepositoryProvider = Provider<RecruitPostRepository>(
  (ref) => getIt<RecruitPostRepository>(),
  dependencies: const [],
);

/// 팀 모집 탭 공고 목록·찜 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final recruitPostListRepositoryProvider = Provider<RecruitPostListRepository>(
  (ref) => getIt<RecruitPostListRepository>(),
  dependencies: const [],
);

/// 저장한 공고(찜 목록) 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final recruitFavoriteRepositoryProvider = Provider<RecruitFavoriteRepository>(
  (ref) => getIt<RecruitFavoriteRepository>(),
  dependencies: const [],
);

/// 필터 시트의 공연 지역 선택지. 저장소가 한 번 받은 값을 담아 둔다.
final recruitRegionsProvider = FutureProvider.autoDispose<List<RecruitRegion>>(
  (ref) => ref.watch(recruitPostListRepositoryProvider).fetchRegions(),
  dependencies: [recruitPostListRepositoryProvider],
);

/// 필터 시트 개수 미리보기를 묻기 전 기다리는 시간.
const recruitPostCountDebounce = Duration(milliseconds: 300);

/// 필터 시트에서 고르는 중인 조건의 공고 수 (`공고 8개 보기`). 시트를 닫으면 버린다.
final recruitPostCountProvider = FutureProvider.autoDispose
    .family<int, RecruitPostFilter>(
      (ref, filter) async {
        // 칩을 빠르게 여러 번 누르면 마지막 조건만 묻는다. 그사이 조건이 바뀌면
        // 이 Provider는 버려지고(autoDispose) 서버에 보내지 않는다.
        await Future<void>.delayed(recruitPostCountDebounce);
        if (!ref.mounted) return 0;
        final page = await ref
            .read(recruitPostListRepositoryProvider)
            .fetchPage(filter, page: 1);
        return page.totalCount;
      },
      dependencies: [recruitPostListRepositoryProvider],
      // 개수는 버튼 글자일 뿐이라 실패해도 다시 묻지 않고 `공고 보기`로 둔다.
      retry: (count, error) => null,
    );

/// 공고를 쓸 공연 조회 저장소. 공연 기능의 저장소를 그대로 쓴다.
final recruitPostConcertRepositoryProvider = Provider<ConcertRepository>(
  (ref) => getIt<ConcertRepository>(),
  dependencies: const [],
);

/// 공고를 쓸 공연. 작성 화면이 마감일 상한(공연 날짜)과 작성 가능 여부(대표자·공고 없음)를 본다.
/// 주소로 바로 열어도 같은 값을 쓰도록 공연 페이지에서 넘겨받지 않고 다시 읽는다.
final recruitPostConcertProvider = FutureProvider.autoDispose
    .family<ConcertDetail, int>(
      (ref, concertId) => ref
          .watch(recruitPostConcertRepositoryProvider)
          .fetchDetail(concertId),
      dependencies: [recruitPostConcertRepositoryProvider],
      retry: (count, error) => switch (error) {
        ApiException(statusCode: 403 || 404) => null,
        _ => ProviderContainer.defaultRetry(count, error),
      },
    );

/// 수정할 공고. 수정 화면이 읽어 폼을 채운다. 마감된 공고는 화면이 수정을 막는다.
final recruitPostEditableProvider = FutureProvider.autoDispose
    .family<RecruitPostEditable, int>(
      (ref, recruitPostId) =>
          ref.watch(recruitPostRepositoryProvider).fetchEditable(recruitPostId),
      dependencies: [recruitPostRepositoryProvider],
      // 없는 공고는 다시 읽어도 같다.
      retry: (count, error) => switch (error) {
        RecruitPostFailure(reason: RecruitPostFailureReason.postMissing) =>
          null,
        _ => ProviderContainer.defaultRetry(count, error),
      },
    );

/// 서버 업무 시간대(Asia/Seoul) 기준 오늘. 마감일 검증과 달력이 같은 값을 쓰고, 테스트는 고정 날짜로 바꿔 끼운다.
final recruitPostTodayProvider = Provider<DateTime Function()>(
  (ref) =>
      () => concertBusinessDate(DateTime.now()),
  dependencies: const [],
);

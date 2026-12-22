import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/error/app_exception.dart';
import '../../../../core/sdk/link_opener.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../performances/data/repositories/concert_participants_repository.dart';
import '../../../performances/data/repositories/concert_repository.dart';
import '../../../uploads/data/repositories/upload_repository.dart';
import '../../data/repositories/feed_repository.dart';
import '../../models/feed_post.dart';

/// 피드 저장소 연결 Provider. 로그인 세션마다 새로 만든다 (app `ConcertSessionScope`가 바꿔 끼운다).
/// 테스트는 overrides로 바꿔 끼운다.
final feedRepositoryProvider = Provider<FeedRepository>(
  (ref) => getIt<FeedRepository>(),
  dependencies: const [],
);

/// 글쓴이 권한(대표자인지)과 내 밴드를 읽을 공연 저장소. 공연 기능의 저장소를 그대로 쓴다.
final feedConcertRepositoryProvider = Provider<ConcertRepository>(
  (ref) => getIt<ConcertRepository>(),
  dependencies: const [],
);

/// 내 밴드 이름을 읽을 참여 밴드 저장소. 공연 기능의 저장소를 그대로 쓴다.
final feedParticipantsRepositoryProvider =
    Provider<ConcertParticipantsRepository>(
      (ref) => getIt<ConcertParticipantsRepository>(),
      dependencies: const [],
    );

/// 글 상세의 링크·첨부 파일을 앱 밖에서 연다. 테스트는 바꿔 끼운다.
final feedLinkOpenerProvider = Provider<LinkOpener>(
  (ref) => getIt<LinkOpener>(),
  dependencies: const [],
);

/// 글쓰기의 앨범·카메라. 테스트는 바꿔 끼운다.
final feedPhotoPickerProvider = Provider<PhotoPicker>(
  (ref) => getIt<PhotoPicker>(),
  dependencies: const [],
);

/// 글 사진 업로드 (`FEED_IMAGE`). 테스트는 바꿔 끼운다.
final feedUploadRepositoryProvider = Provider<UploadRepository>(
  (ref) => getIt<UploadRepository>(),
  dependencies: const [],
);

/// 지금 시각. "10분 전" 같은 글 시간에 쓰고, 테스트는 고정 시각으로 바꿔 끼운다.
final feedClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
  dependencies: const [],
);

/// 이 공연에서 글을 쓰는 나. 공지 스위치는 [isHostLeader]만 보고, 우리 팀 공개는 [bands]에서 고른다.
class FeedWriter {
  const FeedWriter({required this.isHostLeader, required this.bands});

  /// 공연 대표자. 서버 응답 권한만 본다.
  final bool isHostLeader;

  /// 이 공연에 참여한 내 밴드. 두 팀에 속하면 둘이다.
  final List<FeedBand> bands;
}

/// 공연 ID별 [FeedWriter]. 공연 상세와 참여 밴드를 읽어 내 밴드 이름을 찾는다.
final feedWriterProvider = FutureProvider.autoDispose.family<FeedWriter, int>(
  (ref, concertId) async {
    final concerts = ref.watch(feedConcertRepositoryProvider);
    final participants = ref.watch(feedParticipantsRepositoryProvider);
    // 명단은 상세와 서로 필요하지 않으니 먼저 시작해 두 요청을 동시에 보낸다.
    // 이름을 못 읽어도 글은 쓸 수 있다. 화면은 "내 밴드"로 보인다.
    Future<Map<int, String>> readNames() async {
      try {
        final roster = await participants.fetchParticipants(concertId);
        return {for (final band in roster.teams) band.bandId: band.name};
      } on Object {
        return <int, String>{};
      }
    }

    final namesRequest = readNames();
    final detail = await concerts.fetchDetail(concertId);
    final names = await namesRequest;
    return FeedWriter(
      isHostLeader: detail.myPermissions.isHostLeader,
      bands: [
        for (final bandId in detail.myBandIds)
          FeedBand(bandId: bandId, name: names[bandId] ?? '내 밴드'),
      ],
    );
  },
  dependencies: [
    feedConcertRepositoryProvider,
    feedParticipantsRepositoryProvider,
  ],
  retry: (count, error) => switch (error) {
    ApiException(statusCode: 403 || 404) => null,
    _ => ProviderContainer.defaultRetry(count, error),
  },
);

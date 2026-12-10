import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/auth/presentation/views/splash_view.dart';
import '../features/entry/presentation/providers/live_entry_providers.dart';
import '../features/feeds/presentation/providers/feed_providers.dart';
import '../features/lineup/presentation/providers/lineup_providers.dart';
import '../features/lineup/presentation/view_models/lineup_view_models.dart';
import '../features/notifications/presentation/providers/notification_providers.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';
import '../features/performances/presentation/providers/concert_detail_providers.dart';
import '../features/performances/presentation/providers/concert_edit_providers.dart';
import '../features/performances/presentation/providers/concert_management_providers.dart';
import '../features/performances/presentation/providers/concert_participants_providers.dart';
import '../features/performances/presentation/providers/concert_poster_picker_provider.dart';
import '../features/performances/presentation/providers/concert_recruit_post_providers.dart';
import '../features/performances/presentation/providers/my_concerts_providers.dart';
import '../features/recruitments/presentation/providers/recruit_post_providers.dart';
import '../features/schedules/presentation/providers/schedule_providers.dart';
import '../features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import 'concert_lineup_session.dart';
import 'dev_mock_concert_session.dart';
import 'providers.dart';

/// 공연 관리 요청과 알림 목록을 현재 로그인 세션에 한정한다.
/// 세션이 바뀌면 기존 요청·Provider 트리도 함께 버린다.
class ConcertSessionScope extends ConsumerWidget {
  const ConcertSessionScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    if (session.hasError) return child;
    if (session.isLoading) {
      return const SplashView();
    }
    if (session.value == null) return child;
    final repository = ref.watch(sessionConcertRepositoryProvider);
    return ProviderScope(
      key: ObjectKey(repository),
      overrides: [
        liveEntrySessionProvider.overrideWithValue(repository),
        liveTicketSessionProvider.overrideWithValue(repository),
        concertRepositoryProvider.overrideWithValue(repository),
        concertParticipantsRepositoryProvider.overrideWithValue(repository),
        concertManagementRepositoryProvider.overrideWithValue(repository),
        feedConcertRepositoryProvider.overrideWithValue(repository),
        feedParticipantsRepositoryProvider.overrideWithValue(repository),
        // 피드 글 목록은 세션 동안만 기억한다. 피드를 열 때만 만든다.
        feedRepositoryProvider.overrideWith(
          (ref) => ref.watch(sessionFeedRepositoryProvider),
        ),
        // 알림 화면을 열 때만 만든다.
        notificationRepositoryProvider.overrideWith(
          (ref) => ref.watch(sessionNotificationRepositoryProvider),
        ),
        scheduleConcertRepositoryProvider.overrideWithValue(repository),
        scheduleParticipantsRepositoryProvider.overrideWithValue(repository),
        // 로그인 세션이 바뀌면 일정 화면 상태를 버린다. 일정 탭을 열 때만 만든다.
        scheduleRepositoryProvider.overrideWith(
          (ref) => ref.watch(sessionScheduleRepositoryProvider),
        ),
        if (repository is ConcertLineupSession) ...[
          lineupRepositoryProvider.overrideWithValue(repository.lineup),
          concertLineupRefreshProvider.overrideWith(
            (scope) => (concertId, bandId) {
              scope.invalidate(lineupProvider(concertId));
              if (bandId != null) {
                scope.invalidate(
                  setlistProvider((concertId: concertId, bandId: bandId)),
                );
              }
            },
          ),
          myConcertsRepositoryProvider.overrideWith(
            (_) => repository is DevMockConcertSession
                ? repository.myConcerts
                : repository.scopeMyConcerts(
                    ref.read(myConcertsRepositoryProvider),
                  ),
          ),
        ],
        if (repository is DevMockConcertSession) ...[
          concertPosterPreviewOnlyProvider(
            DevMockConcertRepository.mockConcertId,
          ).overrideWithValue(true),
          concertEditRepositoryProvider.overrideWithValue(repository),
          recruitPostConcertRepositoryProvider.overrideWithValue(repository),
          recruitPostRepositoryProvider.overrideWithValue(repository.posts),
          concertRecruitPostRepositoryProvider.overrideWithValue(
            repository.posts,
          ),
        ],
      ],
      child: child,
    );
  }
}

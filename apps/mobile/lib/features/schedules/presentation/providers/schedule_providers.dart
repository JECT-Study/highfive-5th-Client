import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/error/app_exception.dart';
import '../../../performances/data/repositories/concert_participants_repository.dart';
import '../../../performances/data/repositories/concert_repository.dart';
import '../../../performances/models/concert_detail.dart';
import '../../../performances/models/concert_participant.dart';
import '../../data/repositories/schedule_repository.dart';
import '../../models/concert_schedule.dart';
import '../../models/schedule_failure.dart';

/// 일정 저장소 연결 Provider. 로그인 세션마다 새로 만든다 (app `ConcertSessionScope`가 바꿔 끼운다).
/// 테스트는 overrides로 바꿔 끼운다.
final scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (ref) => getIt<ScheduleRepository>(),
  dependencies: const [],
);

/// 공연 날짜와 내 팀을 읽을 공연 저장소. 공연 기능의 저장소를 그대로 쓴다.
final scheduleConcertRepositoryProvider = Provider<ConcertRepository>(
  (ref) => getIt<ConcertRepository>(),
  dependencies: const [],
);

/// 내 팀 이름을 읽을 참여 밴드 저장소. 공연 기능의 저장소를 그대로 쓴다.
final scheduleParticipantsRepositoryProvider =
    Provider<ConcertParticipantsRepository>(
      (ref) => getIt<ConcertParticipantsRepository>(),
      dependencies: const [],
    );

/// 지금 시각. 처음 보일 달과 오늘 일정 표시에 쓰고, 테스트는 고정 시각으로 바꿔 끼운다.
final scheduleClockProvider = Provider<DateTime Function()>(
  (ref) => DateTime.now,
  dependencies: const [],
);

/// 일정 탭이 보이는 공연 날 카드 (Figma 1372:5818의 진한 카드). 공연 날짜가 미정이면 없다.
class ConcertDay {
  const ConcertDay({
    required this.title,
    required this.date,
    this.startTime,
    this.place,
  });

  final String title;
  final DateTime date;
  final ScheduleTime? startTime;
  final String? place;
}

/// 이 공연에서의 나: 내 팀과 공연 날.
class ScheduleMember {
  const ScheduleMember({required this.bands, this.concertDay});

  /// 이 공연에 참여한 내 팀. 두 팀에 속하면 둘이다.
  final List<ScheduleBand> bands;
  final ConcertDay? concertDay;
}

/// 공연 ID별 [ScheduleMember]. 공연 상세와 참여 밴드를 읽어 내 팀 이름을 찾는다.
final scheduleMemberProvider = FutureProvider.autoDispose
    .family<ScheduleMember, int>(
      (ref, concertId) async {
        final concerts = ref.watch(scheduleConcertRepositoryProvider);
        final participants = ref.watch(scheduleParticipantsRepositoryProvider);
        // 명단은 상세와 서로 필요하지 않으니 먼저 시작해 두 요청을 동시에 보낸다.
        // 이름을 못 읽어도 일정은 등록할 수 있다. 화면은 "내 팀"으로 보인다.
        final namesRequest =
            Future<ConcertRoster>.sync(
              () => participants.fetchParticipants(concertId),
            ).then<Map<int, String>>(
              (roster) => {
                for (final band in roster.teams) band.bandId: band.name,
              },
              onError: (Object _, StackTrace _) => <int, String>{},
            );
        final detail = await concerts.fetchDetail(concertId);
        final names = await namesRequest;
        return ScheduleMember(
          bands: [
            for (final bandId in detail.myBandIds)
              ScheduleBand(bandId: bandId, name: names[bandId] ?? '내 팀'),
          ],
          concertDay: _concertDay(detail),
        );
      },
      dependencies: [
        scheduleConcertRepositoryProvider,
        scheduleParticipantsRepositoryProvider,
      ],
      retry: (count, error) => switch (error) {
        ApiException(statusCode: 403 || 404) => null,
        _ => ProviderContainer.defaultRetry(count, error),
      },
    );

ConcertDay? _concertDay(ConcertDetail detail) {
  final date = switch (detail.performDate) {
    final value? => DateTime.tryParse(value),
    null => null,
  };
  if (date == null) return null;
  return ConcertDay(
    title: detail.title,
    date: DateTime(date.year, date.month, date.day),
    startTime: parseScheduleTime(detail.startTime),
    place: detail.place,
  );
}

/// 서버 시각 문자열 `19:00:00`·`19:00` → [ScheduleTime]. 형식이 다르면 null.
ScheduleTime? parseScheduleTime(String? value) {
  final match = value == null
      ? null
      : RegExp(r'^(\d{2}):(\d{2})(?::\d{2}(?:\.\d+)?)?$').firstMatch(value);
  if (match == null) return null;
  final hour = int.parse(match[1]!);
  final minute = int.parse(match[2]!);
  if (hour > 23 || minute > 59) return null;
  return ScheduleTime(hour, minute);
}

/// 일정 상세의 키. 공연 ID와 일정 ID.
typedef ScheduleKey = ({int concertId, int scheduleId});

/// 일정 한 건 (상세·수정 화면). 저장소가 이 공연이 바뀌었다고 알리면 다시 읽는다.
final scheduleDetailProvider = FutureProvider.autoDispose
    .family<ConcertSchedule, ScheduleKey>(
      (ref, key) {
        final repository = ref.watch(scheduleRepositoryProvider);
        final changes = repository.changes
            .where((concertId) => concertId == key.concertId)
            .listen((_) => ref.invalidateSelf());
        ref.onDispose(changes.cancel);
        return repository.fetchSchedule(key.concertId, key.scheduleId);
      },
      dependencies: [scheduleRepositoryProvider],
      // 없는 일정·남의 일정은 다시 읽어도 같다.
      retry: (count, error) => switch (error) {
        ScheduleFailure(reason: ScheduleFailureReason.failed) =>
          ProviderContainer.defaultRetry(count, error),
        ScheduleFailure() => null,
        _ => ProviderContainer.defaultRetry(count, error),
      },
    );

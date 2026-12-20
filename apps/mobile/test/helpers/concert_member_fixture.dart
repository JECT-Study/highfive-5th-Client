import 'dart:async';

import 'package:highfive/features/performances/data/repositories/concert_participants_repository.dart';
import 'package:highfive/features/performances/data/repositories/concert_repository.dart';
import 'package:highfive/features/performances/models/concert_detail.dart';
import 'package:highfive/features/performances/models/concert_participant.dart';
import 'package:highfive/features/performances/models/concert_status.dart';

/// 내 밴드가 3번인 공연 상세. 대표자 권한이 있다.
ConcertDetail memberFixtureDetail() => const ConcertDetail(
  concertId: 7,
  title: '공연',
  genres: <String>[],
  recruitTeamCount: 4,
  performDate: null,
  startTime: null,
  endTime: null,
  place: null,
  address: null,
  region: null,
  rentalFee: null,
  posterImageUrl: null,
  status: ConcertStatus.preparing,
  hostBandId: 1,
  myBandIds: <int>[3],
  myPermissions: ConcertPermissions(isHostLeader: true, isTeamLeader: false),
  recruitment: null,
  version: 1,
  updatedAt: '2026-01-01T00:00:00',
);

/// 3번 밴드 이름이 '밴드 셋'인 명단.
ConcertRoster memberFixtureRoster() => ConcertRoster(const [
  ConcertParticipant(bandId: 3, name: '밴드 셋', isHost: false),
]);

/// 응답을 테스트가 직접 완료시키는 공연 저장소.
class PendingConcertRepository implements ConcertRepository {
  final completer = Completer<ConcertDetail>();
  int calls = 0;

  @override
  Future<ConcertDetail> fetchDetail(int concertId) {
    calls++;
    return completer.future;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// 응답을 테스트가 직접 완료시키는 참여 밴드 저장소.
class PendingParticipantsRepository implements ConcertParticipantsRepository {
  final completer = Completer<ConcertRoster>();
  int calls = 0;

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) {
    calls++;
    return completer.future;
  }
}

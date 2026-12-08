import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/error/app_exception.dart';
import '../../models/concert_access.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_participant.dart';
import '../../models/concert_management_failure.dart';
import '../../models/concert_status.dart';
import 'concert_management_repository.dart';
import 'concert_participants_repository.dart';
import 'concert_repository.dart';
import 'my_concerts_repository.dart';

/// GET/DELETE 미배포용 메모리 저장소. 같은 인스턴스를 조회·명령 DI에 등록한다.
/// 삭제 기록과 참여 상태는 라우트/Provider 수명 밖에 두어 재진입에도 유지한다.
class FakeConcertManagementRepository implements ConcertManagementRepository {
  FakeConcertManagementRepository(this._details, this._participantReads);

  final ConcertRepository _details;
  final ConcertParticipantsRepository _participantReads;
  final _deletedIds = <int>{};
  final _removedBandIds = <int, Set<int>>{};
  final _ended = StreamController<void>.broadcast(sync: true);
  var _active = true;

  @override
  bool get active => _active;

  @override
  Stream<void> get sessionEnded => _ended.stream;

  @override
  void endSession() {
    if (!_active) return;
    _active = false;
    _ended.add(null);
    unawaited(_ended.close());
  }

  void _checkSession() {
    if (!_active) {
      throw const ApiException(statusCode: 403, code: 'AUTH_005');
    }
  }

  /// 전체 팀 ID가 필요한 쓰기를 할 때 현재 세션에서 팀을 모두 볼 수 있는지 검사한다.
  @protected
  bool canSeeAllTeams(int concertId, Set<int> bandIds) =>
      active &&
      !_deletedIds.contains(concertId) &&
      !(_removedBandIds[concertId]?.any(bandIds.contains) ?? false);

  @protected
  void checkAvailable(int? concertId) {
    _checkSession();
    if (_deletedIds.contains(concertId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_001');
    }
  }

  /// 서버 목록의 페이지 경계는 유지하고, 이 세션에서 숨긴 공연만 걸러낸다.
  MyConcertsRepository scopeMyConcerts(MyConcertsRepository source) =>
      _VisibleMyConcerts(this, source);

  @override
  Future<ConcertDetail> fetchDetail(int concertId) async {
    checkAvailable(concertId);
    final detail = await _details.fetchDetail(concertId);
    checkAvailable(concertId);
    final removed = _removedBandIds[concertId];
    if (removed == null) return detail;
    final recruitment = detail.recruitment;
    final participants = await readRoster(concertId);
    checkAvailable(concertId);
    return detail.copyWith(
      myBandIds: detail.myBandIds.where((id) => !removed.contains(id)).toList(),
      recruitment: recruitment?.copyWith(
        joinedTeamCount: participants.teams
            .where((team) => !team.isHost && !removed.contains(team.bandId))
            .length,
      ),
    );
  }

  @protected
  Future<ConcertRoster> readRoster(int concertId) =>
      _participantReads.fetchParticipants(concertId);

  @override
  Future<ConcertRoster> fetchParticipants(int concertId) async {
    checkAvailable(concertId);
    final participants = await readRoster(concertId);
    final visible = visibleTeams(
      concertId,
      participants.teams,
      (team) => team.bandId,
    );
    if (identical(visible, participants.teams)) return participants;
    return ConcertRoster(
      visible,
      emptySlotCount: switch (participants.emptySlotCount) {
        final count? => count + participants.teams.length - visible.length,
        null => null,
      },
    );
  }

  /// 조회 완료 시점의 세션과 숨김 상태를 적용한다. 저장된 ID 집합은 외부에 넘기지 않는다.
  @protected
  List<T> visibleTeams<T>(
    int concertId,
    List<T> teams,
    int Function(T) bandId,
  ) {
    checkAvailable(concertId);
    final removed = _removedBandIds[concertId];
    if (removed == null || removed.isEmpty) return teams;
    return teams.where((team) => !removed.contains(bandId(team))).toList();
  }

  @override
  Future<void> deleteConcert(int concertId) async {
    checkAvailable(concertId);
    // 쓰기 판정은 모집 현황을 합성하는 조회가 아닌 원본의 마지막 권한·상태로 한다.
    final detail = await _details.fetchDetail(concertId);
    checkAvailable(concertId);
    final access = ConcertAccess(detail);
    if (!access.canManage) {
      throw const ApiException(statusCode: 403, code: 'AUTH_005');
    }
    if (detail.status == ConcertStatus.unknown) {
      throw ConcertManagementFailure.unknownStatus;
    }
    if (!access.canDelete) {
      throw const ApiException(statusCode: 409, code: 'CONCERT_009');
    }
    _checkSession();
    if (!_deletedIds.add(concertId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_001');
    }
  }

  @override
  Future<void> removeBand(int concertId, int bandId) async {
    final participants = await fetchParticipants(concertId);
    // 조회 중 권한이 바뀔 수 있으므로 마지막 await 뒤의 값으로 확정한다.
    final detail = await _details.fetchDetail(concertId);
    checkAvailable(concertId);
    if (!ConcertAccess(detail).canManage) {
      throw const ApiException(statusCode: 403, code: 'AUTH_005');
    }
    final matching = participants.teams.where((team) => team.bandId == bandId);
    if (matching.isEmpty) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_007');
    }
    if (bandId == detail.hostBandId || matching.first.isHost) {
      throw const ApiException(statusCode: 409, code: 'CONCERT_008');
    }
    _checkSession();
    if (_deletedIds.contains(concertId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_001');
    }
    if (!(_removedBandIds[concertId] ??= {}).add(bandId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_007');
    }
  }
}

class _VisibleMyConcerts implements MyConcertsRepository {
  const _VisibleMyConcerts(this._session, this._source);

  final FakeConcertManagementRepository _session;
  final MyConcertsRepository _source;

  @override
  Future<MyConcertPage> fetchPage(
    MyConcertType type, {
    required int page,
  }) async {
    _session._checkSession();
    final result = await _source.fetchPage(type, page: page);
    _session._checkSession();
    if (_session._deletedIds.isEmpty) return result;
    return (
      items: [
        for (final concert in result.items)
          if (!_session._deletedIds.contains(concert.concertId)) concert,
      ],
      hasNext: result.hasNext,
    );
  }
}

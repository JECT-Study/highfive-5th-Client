import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/error/app_exception.dart';
import '../../models/concert_access.dart';
import '../../models/concert_detail.dart';
import '../../models/concert_participant.dart';
import '../../models/concert_management_failure.dart';
import '../../models/concert_status.dart';
import '../services/concert_management_service.dart';
import 'concert_management_repository.dart';
import 'concert_participants_repository.dart';
import 'concert_repository.dart';
import 'my_concerts_repository.dart';

/// 로그인 세션을 벗어난 응답을 버리고, 삭제보다 먼저 출발한 조회를 걸러낸다.
class SessionConcertManagementRepository
    implements ConcertManagementRepository {
  SessionConcertManagementRepository(
    this._details,
    this._participantReads,
    ConcertManagementService service, {
    this._localConcertId,
  }) : _service = service;

  SessionConcertManagementRepository.local(
    this._details,
    this._participantReads,
  ) : _service = null,
      _localConcertId = null;

  final ConcertManagementService? _service;
  final int? _localConcertId;
  final _pendingWrites = <(int, int?), Future<void>>{};
  final _readVersions = <int, int>{};

  @override
  bool usesLocalManagement(int concertId) =>
      _service == null || concertId == _localConcertId;

  @protected
  int readVersion(int concertId) => _readVersions[concertId] ?? 0;

  /// 조회 도중 공연·팀 DELETE가 끝났으면 이전 응답으로 현재 상태를 판단할 수 없다.
  @protected
  bool needsFreshRead(int concertId, int version) {
    checkAvailable(concertId);
    return version != readVersion(concertId);
  }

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
    final version = readVersion(concertId);
    final detail = await _details.fetchDetail(concertId);
    if (needsFreshRead(concertId, version)) {
      return fetchDetail(concertId);
    }
    final removed = _removedBandIds[concertId];
    if (removed == null || !usesLocalManagement(concertId)) return detail;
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
    final version = readVersion(concertId);
    final participants = await readRoster(concertId);
    if (needsFreshRead(concertId, version)) return fetchParticipants(concertId);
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
    // 제외 이후 시작한 조회는 서버가 다시 합류시킨 팀도 그대로 보여 준다.
    if (!usesLocalManagement(concertId)) {
      removed.removeAll(teams.map(bandId));
      return teams;
    }
    return teams.where((team) => !removed.contains(bandId(team))).toList();
  }

  @override
  Future<void> deleteConcert(int concertId) =>
      _write(concertId, null, () => _deleteConcert(concertId));

  // 실제 DELETE가 진행 중이면 같은 명령은 그 요청의 결과를 함께 받는다.
  Future<void> _write(
    int concertId,
    int? bandId,
    Future<void> Function() send,
  ) {
    if (usesLocalManagement(concertId)) return send();
    final key = (concertId, bandId);
    return _pendingWrites.putIfAbsent(
      key,
      () => send().whenComplete(() {
        _pendingWrites.remove(key);
      }),
    );
  }

  // 응답이 유실되거나 5xx가 와도 서버가 이미 반영했을 수 있다.
  // 전송 이전에 시작한 조회만 다시 읽고, 삭제·제외 표시는 성공 응답 뒤에 남긴다.
  Future<void> _trackDelete(int concertId, Future<void> request) =>
      request.whenComplete(() {
        _readVersions[concertId] = readVersion(concertId) + 1;
      });

  Future<void> _deleteConcert(int concertId) async {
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
    if (!access.canDelete(allowPreviewStatus: usesLocalManagement(concertId))) {
      throw const ApiException(statusCode: 409, code: 'CONCERT_009');
    }
    if (!usesLocalManagement(concertId)) {
      await _trackDelete(concertId, _service!.deleteConcert(concertId));
      _checkSession();
    }
    if (!_deletedIds.add(concertId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_001');
    }
  }

  @override
  Future<void> removeBand(int concertId, int bandId) =>
      _write(concertId, bandId, () => _removeBand(concertId, bandId));

  Future<void> _removeBand(int concertId, int bandId) async {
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
    if (!usesLocalManagement(concertId)) {
      await _trackDelete(concertId, _service!.removeBand(concertId, bandId));
      checkAvailable(concertId);
    }
    if (!(_removedBandIds[concertId] ??= {}).add(bandId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_007');
    }
  }
}

class _VisibleMyConcerts implements MyConcertsRepository {
  const _VisibleMyConcerts(this._session, this._source);

  final SessionConcertManagementRepository _session;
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

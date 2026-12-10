import '../core/error/app_exception.dart';
import '../features/lineup/data/repositories/lineup_repository.dart';
import '../features/lineup/data/repositories/network_lineup_repository.dart';
import '../features/lineup/data/services/lineup_service.dart';
import '../features/lineup/models/lineup.dart';
import '../features/performances/data/repositories/session_concert_management_repository.dart';

/// 공연의 상세·참여 밴드와 라인업이 같은 세션의 숨김 상태를 읽는다.
class ConcertLineupSession extends SessionConcertManagementRepository {
  ConcertLineupSession(
    super.details,
    super.participantReads,
    this._service,
    super.managementService, {
    super.localConcertId,
  });

  final LineupService _service;
  late final _remote = _SessionLineupRepository(_service, this);
  LineupRepository get lineup => _remote;

  // 화면에 보낸 목록과 서버가 요구하는 전체 참여 팀 목록이 같은지 확인하는 용도다.
  final _serverBands = <int, Set<int>>{};

  bool _canReorder(int concertId) {
    final ids = _serverBands[concertId];
    return ids != null && ids.isNotEmpty && canSeeAllTeams(concertId, ids);
  }

  // 직접 주소로 열 때도 서버에서 팀별 권한을 읽되, 이 세션에서 숨긴 밴드는 제외한다.
  bool _canOpenBand(int concertId, int bandId) =>
      canSeeAllTeams(concertId, {bandId});

  void _checkBand(int concertId, int bandId) {
    checkAvailable(concertId);
    if (!_canOpenBand(concertId, bandId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_007');
    }
  }

  Future<Lineup> _readVisibleLineup(
    int concertId,
    Future<Lineup> Function(int) fetch,
  ) async {
    checkAvailable(concertId);
    // 새 조회가 시작되면 이전 권한을 버린다. 늦은 응답은 자기 집합만 채운다.
    final ids = <int>{};
    _serverBands[concertId] = ids;
    // 이 요청의 집합을 유지해야 더 늦게 시작한 조회의 편집 권한을 덮어쓰지 않는다.
    late Lineup result;
    late int version;
    do {
      version = readVersion(concertId);
      result = await fetch(concertId);
    } while (needsFreshRead(concertId, version));
    final teams = result.teams;
    final visible = visibleTeams(concertId, teams, (team) => team.band.bandId);
    ids.addAll(teams.map((team) => team.band.bandId));
    if (ids.length != teams.length || ids.any((id) => id <= 0)) {
      ids.clear();
    }
    if (identical(visible, teams)) return result;
    return result.copyWith(
      teams: visible,
      emptySlotCount: result.emptySlotCount + teams.length - visible.length,
    );
  }

  Future<void> _saveOrder(
    int concertId,
    List<int> bandIds,
    Future<void> Function(int, List<int>) save,
  ) async {
    checkAvailable(concertId);
    final ids = _serverBands[concertId];
    if (ids == null ||
        ids.isEmpty ||
        !canSeeAllTeams(concertId, ids) ||
        bandIds.length != ids.length ||
        !bandIds.toSet().containsAll(ids)) {
      throw const ApiException(statusCode: 409, code: 'CONCERT_014');
    }
    await save(concertId, bandIds);
    checkAvailable(concertId);
  }

  @override
  void endSession() {
    _serverBands.clear();
    super.endSession();
  }
}

class _SessionLineupRepository extends NetworkLineupRepository {
  _SessionLineupRepository(super.service, this._session);
  final ConcertLineupSession _session;

  @override
  Future<Lineup> getLineup(int concertId) =>
      _session._readVisibleLineup(concertId, super.getLineup);

  @override
  bool supportsEditing(int concertId, {int? bandId}) =>
      super.supportsEditing(concertId, bandId: bandId) &&
      (bandId == null
          ? _session._canReorder(concertId)
          : _session._canOpenBand(concertId, bandId));

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) async {
    _session._checkBand(concertId, bandId);
    final setlist = await super.getSetlist(concertId, bandId);
    _session._checkBand(concertId, bandId);
    return setlist;
  }

  @override
  Future<void> saveSetlist(
    int concertId,
    int bandId,
    List<LineupSong> songs,
  ) async {
    _session._checkBand(concertId, bandId);
    await super.saveSetlist(concertId, bandId, songs);
    _session._checkBand(concertId, bandId);
  }

  @override
  Future<void> saveLineup(int concertId, List<int> bandIds) =>
      _session._saveOrder(concertId, bandIds, super.saveLineup);
}

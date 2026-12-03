import '../features/lineup/data/repositories/lineup_repository.dart';
import '../features/lineup/data/repositories/network_lineup_repository.dart';
import '../features/lineup/data/services/lineup_service.dart';
import '../features/lineup/models/lineup.dart';
import '../features/performances/data/repositories/fake_concert_management_repository.dart';

/// 공연의 상세·참여 밴드와 라인업이 같은 세션의 숨김 상태를 읽는다.
class ConcertLineupSession extends FakeConcertManagementRepository {
  ConcertLineupSession(super.details, super.participantReads, this._service);

  final LineupService _service;
  late final _remote = _SessionLineupRepository(_service, this);
  LineupRepository get lineup => _remote;

  Future<Lineup> _readVisibleLineup(
    int concertId,
    Future<Lineup> Function(int) fetch,
  ) async {
    checkAvailable(concertId);
    final result = await fetch(concertId);
    final teams = result.teams;
    final visible = visibleTeams(concertId, teams, (team) => team.band.bandId);
    if (identical(visible, teams)) return result;
    return result.copyWith(
      teams: visible,
      emptySlotCount: result.emptySlotCount + teams.length - visible.length,
    );
  }
}

class _SessionLineupRepository extends NetworkLineupRepository {
  _SessionLineupRepository(super.service, this._session);
  final ConcertLineupSession _session;

  @override
  Future<Lineup> getLineup(int concertId) =>
      _session._readVisibleLineup(concertId, super.getLineup);
}

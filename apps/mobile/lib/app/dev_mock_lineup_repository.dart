import '../features/lineup/data/repositories/fake_lineup_repository.dart';
import '../features/lineup/data/repositories/lineup_repository.dart';
import '../features/lineup/models/lineup.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';

/// 개발용 예시 공연은 메모리를 사용하고 실제 공연의 조회·순서 저장은 서버로 보낸다.
class DevMockLineupRepository extends FakeLineupRepository {
  DevMockLineupRepository(this._remote, this._checkAvailable)
    : super(concertIds: const [DevMockConcertRepository.mockConcertId]);

  final LineupRepository _remote;

  final void Function(int?) _checkAvailable;

  @override
  bool supportsEditing(int concertId, {int? bandId}) =>
      concertId == DevMockConcertRepository.mockConcertId
      ? super.supportsEditing(concertId, bandId: bandId)
      : _remote.supportsEditing(concertId, bandId: bandId);

  @override
  bool supportsManualCovers(int concertId) =>
      concertId == DevMockConcertRepository.mockConcertId
      ? super.supportsManualCovers(concertId)
      : _remote.supportsManualCovers(concertId);

  @override
  Future<void> saveLineup(int concertId, List<int> bandIds) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.saveLineup(concertId, bandIds);
    }
    _checkAvailable(concertId);
    await super.saveLineup(concertId, bandIds);
    _checkAvailable(concertId);
  }

  @override
  Future<Lineup> getLineup(int concertId) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.getLineup(concertId);
    }
    _checkAvailable(concertId);
    final result = await super.getLineup(concertId);
    _checkAvailable(concertId);
    return result;
  }

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.getSetlist(concertId, bandId);
    }
    _checkAvailable(concertId);
    final result = await super.getSetlist(concertId, bandId);
    _checkAvailable(concertId);
    return result;
  }

  @override
  Future<void> saveSetlist(
    int concertId,
    int bandId,
    List<LineupSong> songs,
  ) async {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.saveSetlist(concertId, bandId, songs);
    }
    _checkAvailable(concertId);
    await super.saveSetlist(concertId, bandId, songs);
    _checkAvailable(concertId);
  }

  @override
  Future<List<LineupSong>> searchSongs(int concertId, String keyword) {
    if (concertId != DevMockConcertRepository.mockConcertId) {
      return _remote.searchSongs(concertId, keyword);
    }
    _checkAvailable(concertId);
    return super.searchSongs(concertId, keyword);
  }
}

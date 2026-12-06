import '../features/lineup/data/repositories/fake_lineup_repository.dart';
import '../features/lineup/data/repositories/lineup_repository.dart';
import '../features/lineup/models/lineup.dart';
import '../features/performances/data/repositories/dev_mock_concert_repository.dart';

/// 명시적 개발용 공연만 메모리에서 편집한다. 서버 공연은 실제 순서와 곡 미리보기를 읽는다.
class DevMockLineupRepository extends FakeLineupRepository {
  DevMockLineupRepository(this._remote, this._checkAvailable)
    : super(concertIds: const [DevMockConcertRepository.mockConcertId]);

  final LineupRepository _remote;

  final void Function(int?) _checkAvailable;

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
  Future<List<LineupSong>> searchSongs(String keyword) {
    _checkAvailable(DevMockConcertRepository.mockConcertId);
    return super.searchSongs(keyword);
  }
}

import '../../models/lineup.dart';

abstract interface class LineupRepository {
  /// 공연 전체 순서를 바꿀 수 있는지, [bandId]가 있으면 그 팀의 설정을 열 수 있는지.
  bool supportsEditing(int concertId, {int? bandId});

  Future<Lineup> getLineup(int concertId);
  Future<void> saveLineup(int concertId, List<int> bandIds);
  Future<BandSetlist> getSetlist(int concertId, int bandId);
  Future<void> saveSetlist(int concertId, int bandId, List<LineupSong> songs);
  Future<List<LineupSong>> searchSongs(String keyword);
}

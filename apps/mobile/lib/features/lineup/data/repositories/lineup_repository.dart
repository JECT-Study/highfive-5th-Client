import '../../models/lineup.dart';

abstract interface class LineupRepository {
  /// 이 공연에서 순서 변경과 전체 셋리스트 기능을 지원하는지.
  bool supportsEditing(int concertId, {int? bandId});

  Future<Lineup> getLineup(int concertId);
  Future<void> saveLineup(int concertId, List<int> bandIds);
  Future<BandSetlist> getSetlist(int concertId, int bandId);
  Future<void> saveSetlist(int concertId, int bandId, List<LineupSong> songs);
  Future<List<LineupSong>> searchSongs(String keyword);
}

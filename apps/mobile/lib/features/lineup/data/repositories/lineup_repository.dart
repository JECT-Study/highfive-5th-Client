import '../../models/lineup.dart';

abstract interface class LineupRepository {
  /// 공연 전체 순서를 바꿀 수 있는지, [bandId]가 있으면 그 팀의 설정을 열 수 있는지.
  bool supportsEditing(int concertId, {int? bandId});

  /// 검색 ID가 없는 일반 곡을 이 공연의 저장소에서 지원하는지 확인한다.
  bool supportsManualCovers(int concertId);

  Future<Lineup> getLineup(int concertId);
  Future<void> saveLineup(int concertId, List<int> bandIds);
  Future<BandSetlist> getSetlist(int concertId, int bandId);
  Future<void> saveSetlist(int concertId, int bandId, List<LineupSong> songs);
  Future<List<LineupSong>> searchSongs(int concertId, String keyword);
}

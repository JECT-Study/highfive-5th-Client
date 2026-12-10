import '../../models/lineup.dart';

/// 저장 API에는 재생 링크와 자작곡의 검색 전용 필드를 보내지 않는다.
Map<String, Object?> setlistRequest(List<LineupSong> songs) => {
  'songs': [
    for (final song in songs)
      {
        'type': switch (song.type) {
          SongType.original => 'ORIGINAL',
          SongType.searched => 'SEARCHED',
          SongType.manual => throw UnsupportedError(
            '직접 입력한 일반 곡은 서버에 저장할 수 없어요.',
          ),
        },
        'songTitle': song.songTitle,
        if (song.artist != null) 'artist': song.artist,
        if (song.durationSeconds != null)
          'durationSeconds': song.durationSeconds,
        if (song.type == SongType.searched) ...{
          'trackId': song.trackId,
          if (song.albumImageUrl != null) 'albumImageUrl': song.albumImageUrl,
        },
      },
  ],
};

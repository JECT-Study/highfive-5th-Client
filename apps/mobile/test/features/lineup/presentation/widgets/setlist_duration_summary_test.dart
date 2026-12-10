import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/lineup/data/repositories/fake_lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/lineup/presentation/widgets/setlist_duration_summary.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _Repository extends FakeLineupRepository {
  final reads = <(int, int)>[];
  final responses = <Completer<BandSetlist>>[];

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) {
    reads.add((concertId, bandId));
    final request = Completer<BandSetlist>();
    responses.add(request);
    return request.future;
  }
}

Future<_Repository> _open(WidgetTester tester) async {
  final repository = _Repository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [lineupRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: SetlistDurationSummary(concertId: 1, bandId: 7),
        ),
      ),
    ),
  );
  return repository;
}

const _song = LineupSong(type: SongType.original, songTitle: 'song');
const _setlist = BandSetlist(
  isHost: false,
  canEdit: false,
  band: LineupBand(bandId: 7, name: 'team', genres: [], memberCount: 5),
  songs: [],
);

void main() {
  testWidgets('선택한 팀 조회가 실패하면 다시 읽어 전체 곡 재생 시간을 합산한다', (tester) async {
    final repository = await _open(tester);
    expect(repository.reads, [(1, 7)]);
    expect(find.byKey(SetlistDurationSummary.loadingKey), findsOneWidget);
    repository.responses.single.completeError(const NetworkException());
    await tester.pumpAndSettle();
    final retry = find.byKey(SetlistDurationSummary.retryKey);
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    await tester.pump();
    expect(repository.reads, [(1, 7), (1, 7)]);
    expect(find.byKey(SetlistDurationSummary.loadingKey), findsOneWidget);
    repository.responses.last.complete(
      _setlist.copyWith(
        songs: [
          _song.copyWith(durationSeconds: 80),
          _song.copyWith(durationSeconds: 35),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1:55'), findsOneWidget);
    expect(retry, findsNothing);
  });

  for (final code in [403, 404]) {
    testWidgets('셋리스트 조회가 $code이면 안내를 표시한다', (tester) async {
      final repository = await _open(tester);
      repository.responses.single.completeError(ApiException(statusCode: code));
      await tester.pumpAndSettle();
      expect(find.byKey(SetlistDurationSummary.unavailableKey), findsOneWidget);
      expect(find.byKey(SetlistDurationSummary.retryKey), findsNothing);
    });
  }

  for (final songs in [
    <LineupSong>[],
    [_song.copyWith(durationSeconds: 120), _song],
  ]) {
    testWidgets('총 재생 시간을 확정할 수 없는 ${songs.length}곡은 미정으로 표시한다', (
      tester,
    ) async {
      final repository = await _open(tester);
      repository.responses.single.complete(_setlist.copyWith(songs: songs));
      await tester.pumpAndSettle();
      expect(find.byKey(SetlistDurationSummary.unknownKey), findsOneWidget);
      expect(find.textContaining('2:00'), findsNothing);
    });
  }
}

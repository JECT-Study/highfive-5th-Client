import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/lineup/data/repositories/lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/lineup/presentation/views/lineup_view.dart';
import 'package:highfive/features/lineup/presentation/views/setlist_view.dart';
import 'package:highfive/features/lineup/presentation/widgets/setlist_band_card.dart';
import 'package:highfive/features/lineup/presentation/widgets/song_add_sheet.dart';
import 'package:highfive/features/lineup/presentation/widgets/song_row.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/show_lineup_item.dart';

class _ControlledRepository implements LineupRepository {
  bool editingEnabled = true;
  bool manualCovers = false;

  @override
  bool supportsManualCovers(int concertId) => manualCovers;

  @override
  bool supportsEditing(int concertId, {int? bandId}) => editingEnabled;

  final lineups = <Completer<Lineup>>[];
  final setlists = <Completer<BandSetlist>>[];
  final searches = <Completer<List<LineupSong>>>[];
  final searchKeywords = <String>[];

  @override
  Future<Lineup> getLineup(int concertId) {
    final request = Completer<Lineup>();
    lineups.add(request);
    return request.future;
  }

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) {
    final request = Completer<BandSetlist>();
    setlists.add(request);
    return request.future;
  }

  @override
  Future<List<LineupSong>> searchSongs(int concertId, String keyword) {
    searchKeywords.add(keyword);
    final request = Completer<List<LineupSong>>();
    searches.add(request);
    return request.future;
  }

  @override
  Future<void> saveLineup(int concertId, List<int> bandIds) =>
      throw UnsupportedError('This scenario must not save a lineup.');

  @override
  Future<void> saveSetlist(int concertId, int bandId, List<LineupSong> songs) =>
      throw UnsupportedError('This scenario must not save a setlist.');
}

const _band = LineupBand(
  bandId: 17,
  name: 'Recovery band',
  genres: [],
  memberCount: 3,
);
const _song = LineupSong(
  type: SongType.searched,
  songTitle: 'Recovered song',
  trackId: 'track-17',
  artist: 'Recovery artist',
);
const _team = LineupTeam(
  concertTeamId: 29,
  lineupOrder: 1,
  isHost: true,
  band: _band,
  setlistPreview: [],
  setlistTotalCount: 0,
);

Future<void> _open(
  WidgetTester tester,
  _ControlledRepository repository,
  Widget home,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [lineupRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(theme: AppTheme.light, home: home),
    ),
  );
}

Future<void> _openSearch(
  WidgetTester tester,
  _ControlledRepository repository,
) async {
  await _open(tester, repository, const SetlistView(concertId: 5, bandId: 17));
  repository.setlists.single.complete(
    const BandSetlist(isHost: true, canEdit: true, band: _band, songs: []),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(SetlistView.emptyAddKey));
  await tester.pumpAndSettle();
  expect(find.byKey(SongAddSheet.sheetKey), findsOneWidget);
}

Future<void> _submitSearch(WidgetTester tester) async {
  await tester.showKeyboard(find.byKey(SongAddSheet.queryKey));
  await tester.testTextInput.receiveAction(TextInputAction.search);
  // Flush provider invalidation and its resulting rebuild without waiting for
  // the progress indicator (the repository request is deliberately pending).
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('좁은 화면에서 검색과 직접 입력 시 키보드 위로 초 입력칸과 추가 버튼이 보인다', (tester) async {
    await _openSearch(tester, _ControlledRepository());
    tester.view
      ..physicalSize = const Size(404, 568)
      ..padding = const FakeViewPadding(right: 84)
      ..viewPadding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.reset);
    final query = find.byKey(SongAddSheet.queryKey);
    await tester.enterText(query, '합주곡');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getRect(query).bottom, lessThanOrEqualTo(268));
    final manual = find.byKey(SongAddSheet.originalKey);
    await tester.ensureVisible(manual);
    await tester.pumpAndSettle();
    await tester.tap(manual);
    tester.view.resetViewInsets();
    await tester.pumpAndSettle();
    final seconds = find.byKey(const ValueKey('songManual_seconds'));
    await tester.ensureVisible(seconds);
    await tester.enterText(seconds, '30');
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('songManual_submit'));
    expect(tester.getRect(submit).bottom, lessThanOrEqualTo(268));
    expect(
      tester.getRect(seconds).bottom,
      lessThanOrEqualTo(tester.getRect(submit).top),
    );
    expect(seconds.hitTestable(), findsOneWidget);
    expect(submit.hitTestable(), findsOneWidget);
  });

  testWidgets('읽기 전용 셋리스트에서도 해당 밴드 프로필을 연다', (tester) async {
    final repository = _ControlledRepository();
    var opened = false;
    await _open(
      tester,
      repository,
      SetlistView(
        concertId: 5,
        bandId: _band.bandId,
        onOpenBandProfile: () => opened = true,
      ),
    );
    repository.setlists.single.complete(
      const BandSetlist(isHost: false, canEdit: false, band: _band, songs: []),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SetlistBandCard.profileKey));
    expect(opened, isTrue);
    expect(find.byKey(SetlistView.emptyAddKey), findsNothing);
  });

  for (final empty in [false, true]) {
    testWidgets('끝난 공연은 직접 입력한 곡만 보여 준다 (곡 ${empty ? '없음' : '있음'})', (
      tester,
    ) async {
      final repository = _ControlledRepository();
      await _open(
        tester,
        repository,
        const SetlistView(concertId: 5, bandId: 17, concertEnded: true),
      );
      repository.setlists.single.complete(
        BandSetlist(
          isHost: true,
          canEdit: false,
          band: _band,
          songs: [
            if (!empty)
              const LineupSong(type: SongType.original, songTitle: 'Own song'),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byKey(SetlistView.emptyKey),
        empty ? findsOneWidget : findsNothing,
      );
      expect(find.byKey(SetlistView.emptyAddKey), findsNothing);
      expect(find.byKey(SetlistView.editKey), findsNothing);
      if (!empty) {
        expect(
          tester.widget<Text>(find.byKey(SetlistView.songListTitleKey)).data,
          '직접 입력한 곡',
        );
      }
    });
  }

  for (final (secondDuration, expectedTotal) in [
    (130, '3:15'),
    (null, null),
    (0, null),
  ]) {
    testWidgets('두 번째 곡의 길이가 $secondDuration초인 경우 재생시간 합계 표시', (tester) async {
      final repository = _ControlledRepository();
      await _open(
        tester,
        repository,
        const SetlistView(concertId: 5, bandId: 17),
      );
      repository.setlists.single.complete(
        BandSetlist(
          isHost: true,
          canEdit: true,
          band: _band,
          songs: [
            _song.copyWith(durationSeconds: 65),
            _song.copyWith(durationSeconds: secondDuration),
          ],
        ),
      );
      await tester.pumpAndSettle();
      String? summary() =>
          tester.widget<Text>(find.byKey(SetlistView.songCountKey)).data;
      expect(summary(), expectedTotal == null ? '2곡' : '2곡 · 총 $expectedTotal');
      await tester.tap(find.byKey(SetlistView.editKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(SetlistView.removeKey(1)));
      await tester.pumpAndSettle();
      expect(summary(), '1곡 · 총 1:05');
      await tester.tap(find.byKey(SetlistView.removeKey(0)));
      await tester.pumpAndSettle();
      expect(summary(), '0곡');
    });
  }

  testWidgets('조회 전용 라인업은 서버 순번과 미정 팀을 표시하고 편집 동작을 노출하지 않는다', (tester) async {
    final repository = _ControlledRepository()..editingEnabled = false;
    var opens = 0;
    await _open(
      tester,
      repository,
      LineupView(
        concertId: 5,
        onOpenSetlist: (_) async {
          opens++;
        },
      ),
    );
    final unordered = _team.copyWith(
      concertTeamId: 30,
      lineupOrder: null,
      band: _band.copyWith(bandId: 18),
    );
    repository.lineups.single.complete(
      Lineup(
        teams: [
          _team.copyWith(
            lineupOrder: 3,
            setlistPreview: ['Song'],
            setlistTotalCount: 4,
          ),
          unordered,
        ],
        emptySlotCount: 1,
      ),
    );
    await tester.pumpAndSettle();

    final card = find.byKey(LineupView.teamKey(_band.bandId));
    final preview = tester.widget<ShowLineupItem>(card);
    expect(preview.setList, ['Song']);
    expect(preview.setListMoreLabel, '+3');
    expect(preview.onTap, isNull);
    expect(find.text('3번째'), findsOneWidget);
    expect(find.text('미정'), findsOneWidget);
    expect(find.byKey(LineupView.emptySlotKey), findsOneWidget);
    expect(find.byType(ReorderableListView), findsNothing);
    expect(find.byType(ReorderableDelayedDragStartListener), findsNothing);
    expect(find.byKey(LineupView.positionKey(0)), findsNothing);
    await tester.tap(card);
    expect(opens, 0);
  });

  testWidgets('각 밴드 카드의 ETC 자리에 그 밴드가 입력한 장르를 보인다', (tester) async {
    final repository = _ControlledRepository();
    await _open(
      tester,
      repository,
      LineupView(concertId: 5, onOpenSetlist: (_) async {}),
    );
    final bands = [
      _band.copyWith(genres: ['ROCK', 'ETC'], genreCustomName: ' 슈게이즈 '),
      _band.copyWith(
        bandId: 18,
        genres: ['ETC', 'POP'],
        genreCustomName: '시티팝',
      ),
    ];
    repository.lineups.single.complete(
      Lineup(
        teams: [
          for (final (index, band) in bands.indexed)
            _team.copyWith(
              concertTeamId: index + 1,
              lineupOrder: index + 1,
              band: band,
            ),
        ],
        emptySlotCount: 0,
      ),
    );
    await tester.pumpAndSettle();

    final cards = tester.widgetList<ShowLineupItem>(
      find.byType(ShowLineupItem),
    );
    expect(cards.map((card) => card.details.first), ['록, 슈게이즈', '시티팝, 팝']);
  });

  for (final empty in [true, false]) {
    testWidgets(
      'lineup retries a failed load into ${empty ? 'empty' : 'data'}',
      (tester) async {
        final repository = _ControlledRepository();
        await _open(
          tester,
          repository,
          LineupView(concertId: 5, onOpenSetlist: (_) async {}),
        );
        expect(find.byKey(LineupView.loadingKey), findsOneWidget);
        expect(find.byKey(LineupView.emptyKey), findsNothing);
        expect(find.byKey(LineupView.errorKey), findsNothing);

        repository.lineups.single.completeError(
          StateError('lineup unavailable'),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(LineupView.loadingKey), findsNothing);
        expect(find.byKey(LineupView.errorKey), findsOneWidget);
        expect(find.byKey(LineupView.emptyKey), findsNothing);

        await tester.tap(find.byKey(LineupView.retryKey));
        await tester.pump();
        await tester.pump();
        expect(repository.lineups, hasLength(2));
        expect(find.byKey(LineupView.loadingKey), findsOneWidget);
        expect(find.byKey(LineupView.errorKey), findsNothing);
        repository.lineups.last.complete(
          Lineup(teams: empty ? [] : [_team], emptySlotCount: 0),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(LineupView.loadingKey), findsNothing);
        expect(find.byKey(LineupView.errorKey), findsNothing);
        expect(
          find.byKey(LineupView.emptyKey),
          empty ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(LineupView.teamKey(17)),
          empty ? findsNothing : findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'setlist retries a failed load into ${empty ? 'empty' : 'data'}',
      (tester) async {
        final repository = _ControlledRepository();
        await _open(
          tester,
          repository,
          const SetlistView(concertId: 5, bandId: 17),
        );
        expect(find.byKey(SetlistView.loadingKey), findsOneWidget);
        expect(find.byKey(SetlistView.emptyKey), findsNothing);
        expect(find.byKey(SetlistView.errorKey), findsNothing);

        repository.setlists.single.completeError(
          StateError('setlist unavailable'),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(SetlistView.loadingKey), findsNothing);
        expect(find.byKey(SetlistView.errorKey), findsOneWidget);
        expect(find.byKey(SetlistView.emptyKey), findsNothing);

        await tester.tap(find.byKey(SetlistView.retryKey));
        await tester.pump();
        await tester.pump();
        expect(repository.setlists, hasLength(2));
        expect(find.byKey(SetlistView.loadingKey), findsOneWidget);
        expect(find.byKey(SetlistView.errorKey), findsNothing);
        repository.setlists.last.complete(
          BandSetlist(
            isHost: true,
            canEdit: true,
            band: _band,
            songs: empty ? [] : [_song],
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(SetlistView.loadingKey), findsNothing);
        expect(find.byKey(SetlistView.errorKey), findsNothing);
        expect(
          find.byKey(SetlistView.emptyKey),
          empty ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(SetlistView.songKey(0)),
          empty ? findsNothing : findsOneWidget,
        );
        if (!empty) {
          expect(
            tester.widget<SongRow>(find.byType(SongRow)).title,
            _song.songTitle,
          );
        }
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'song search retries failure into ${empty ? 'empty' : 'data'}',
      (tester) async {
        final repository = _ControlledRepository();
        await _openSearch(tester, repository);
        await tester.enterText(find.byKey(SongAddSheet.queryKey), 'Recovery');
        await _submitSearch(tester);
        expect(find.byKey(SongAddSheet.loadingKey), findsOneWidget);
        expect(find.byKey(SongAddSheet.noResultKey), findsNothing);

        repository.searches.single.completeError(
          StateError('search unavailable'),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(SongAddSheet.errorKey), findsOneWidget);
        expect(find.byKey(SongAddSheet.loadingKey), findsNothing);
        expect(find.byKey(SongAddSheet.noResultKey), findsNothing);

        // The sheet retries through the keyboard search action, not a separate
        // retry button. Re-submit exactly the same query to exercise invalidation.
        await _submitSearch(tester);
        expect(repository.searches, hasLength(2));
        expect(find.byKey(SongAddSheet.loadingKey), findsOneWidget);
        expect(find.byKey(SongAddSheet.errorKey), findsNothing);
        repository.searches.last.complete(empty ? [] : [_song]);
        await tester.pumpAndSettle();

        expect(find.byKey(SongAddSheet.loadingKey), findsNothing);
        expect(find.byKey(SongAddSheet.errorKey), findsNothing);
        expect(
          find.byKey(SongAddSheet.noResultKey),
          empty ? findsOneWidget : findsNothing,
        );
        expect(
          find.byKey(SongAddSheet.resultKey(0)),
          empty ? findsNothing : findsOneWidget,
        );
        if (!empty) {
          final row = tester.widget<SongRow>(
            find.byKey(SongAddSheet.resultKey(0)),
          );
          expect(row.title, _song.songTitle);
        }
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('검색창은 UTF-16 길이 50 안에서 온전한 검색어만 보낸다', (tester) async {
    final repository = _ControlledRepository();
    await _openSearch(tester, repository);
    final query = find.byKey(SongAddSheet.queryKey);
    for (final (input, expected) in [
      ('  ${'한' * 49}A  ', '${'한' * 49}A'),
      ('A' * 51, 'A' * 50),
      ('🎵' * 26, '🎵' * 25),
      ('${'한' * 49}🎵끝', '한' * 49),
      ('${'가' * 48}🎵끝', '${'가' * 48}🎵'),
    ]) {
      await tester.enterText(query, input);
      await _submitSearch(tester);
      expect(repository.searchKeywords.last, expected);
      repository.searches.last.complete([]);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('검색 전에도 직접 입력을 열고, 취소하면 곡을 추가하지 않는다', (tester) async {
    final repository = _ControlledRepository();
    await _openSearch(tester, repository);
    await tester.tap(find.byKey(SongAddSheet.originalKey));
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('songManual_submit'));
    expect(tester.widget<AppButton>(submit).onPressed, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('songManual_title')),
      '초안',
    );
    await tester.pumpAndSettle();
    expect(tester.widget<AppButton>(submit).onPressed, isNotNull);
    final cancel = find.byKey(const ValueKey('songManual_cancel'));
    await tester.ensureVisible(cancel);
    await tester.tap(cancel);
    await tester.pumpAndSettle();

    expect(find.byKey(SongAddSheet.queryKey), findsOneWidget);
    expect(repository.searchKeywords, isEmpty);
    Navigator.of(tester.element(find.byKey(SongAddSheet.queryKey))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(SetlistView.songKey(0)), findsNothing);
  });

  for (final (mode, covers) in [('미리보기 공연', true), ('실제 공연', false)]) {
    testWidgets('$mode 직접 입력이 허용 문자를 검사하고 밴드명 선택을 풀면 이전 아티스트를 복원한다', (
      tester,
    ) async {
      await _openSearch(tester, _ControlledRepository()..manualCovers = covers);
      await tester.tap(find.byKey(SongAddSheet.originalKey));
      await tester.pumpAndSettle();

      Finder field(String name) => find.byKey(ValueKey('songManual_$name'));
      bool canAdd() =>
          tester.widget<AppButton>(field('submit')).onPressed != null;
      Future<void> enter(String name, String value) async {
        await tester.ensureVisible(field(name));
        await tester.enterText(field(name), value);
        await tester.pumpAndSettle();
      }

      for (final (name, value, valid) in [
        if (covers) ...[
          ('title', '🎵' * 51, false),
          ('title', '🎵' * 50, true),
        ] else ...[
          ('title', '🎵', false),
          ('title', '⏰', false),
          ('title', '가' * 51, false),
          ('title', '${'가' * 49}𠀀', false),
          ('title', '${'가' * 48}𠀀', true),
          ('title', '★ ♪ ♥', true),
          ('artist', '☕', false),
        ],
        ('artist', '가' * 31, false),
        ('artist', '가' * 30, true),
        ('minutes', '0', false),
        ('seconds', '60', false),
        ('seconds', '00', false),
        ('seconds', '59', true),
      ]) {
        await enter(name, value);
        expect(canAdd(), valid, reason: '$name=$value');
      }

      final artistInput = find.descendant(
        of: field('artist'),
        matching: find.byType(EditableText),
      );
      for (final expected in [_band.name, '가' * 30]) {
        await tester.ensureVisible(field('original'));
        await tester.tap(field('original'));
        await tester.pumpAndSettle();
        expect(
          tester.widget<EditableText>(artistInput).controller.text,
          expected,
        );
        expect(canAdd(), isTrue);
      }
    });
  }

  testWidgets('49곡에서 검색 곡을 한 번 더 추가하면 50곡에서 시트가 닫히고 추가가 비활성화된다', (
    tester,
  ) async {
    final repository = _ControlledRepository();
    await _open(
      tester,
      repository,
      const SetlistView(concertId: 5, bandId: 17),
    );
    repository.setlists.single.complete(
      BandSetlist(
        isHost: false,
        canEdit: true,
        band: _band,
        songs: List.filled(49, _song),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SetlistView.editKey));
    await tester.pumpAndSettle();
    final addButton = find.byKey(SetlistView.addSongKey);
    await tester.scrollUntilVisible(addButton, 450);
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(SongAddSheet.queryKey), _song.songTitle);
    await _submitSearch(tester);
    repository.searches.single.complete([_song]);
    await tester.pumpAndSettle();
    final resultAdd = find.byKey(SongAddSheet.resultAddKey(0));
    await tester.ensureVisible(resultAdd);
    await tester.tap(resultAdd);
    await tester.pumpAndSettle();
    expect(find.byKey(SongAddSheet.sheetKey), findsNothing);
    await tester.scrollUntilVisible(addButton, 250);
    expect(tester.widget<AppButton>(addButton).onPressed, isNull);
  });

  testWidgets('검색 실패 후 검색어를 직접 입력 제목으로 이어받아 자작곡으로 추가한다', (tester) async {
    final repository = _ControlledRepository();
    await _openSearch(tester, repository);
    const title = 'My original song';
    await tester.enterText(find.byKey(SongAddSheet.queryKey), title);
    await _submitSearch(tester);
    repository.searches.single.completeError(StateError('search unavailable'));
    await tester.pumpAndSettle();
    expect(find.byKey(SongAddSheet.errorKey), findsOneWidget);

    await tester.ensureVisible(find.byKey(SongAddSheet.originalKey));
    await tester.tap(find.byKey(SongAddSheet.originalKey));
    await tester.pumpAndSettle();

    final titleField = find.descendant(
      of: find.byKey(const ValueKey('songManual_title')),
      matching: find.byType(EditableText),
    );
    expect(tester.widget<EditableText>(titleField).controller.text, title);
    final original = find.byKey(const ValueKey('songManual_original'));
    await tester.ensureVisible(original);
    await tester.tap(original);
    await tester.pumpAndSettle();
    final submit = find.byKey(const ValueKey('songManual_submit'));
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(find.byKey(SongAddSheet.sheetKey), findsNothing);
    expect(find.byKey(SetlistView.doneKey), findsOneWidget);
    expect(find.byKey(SetlistView.songKey(0)), findsOneWidget);
    final row = tester.widget<SongRow>(find.byType(SongRow));
    expect(row.title, title);
    expect(row.subtitle, contains(_band.name));
    expect(find.byKey(SetlistView.removeKey(0)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

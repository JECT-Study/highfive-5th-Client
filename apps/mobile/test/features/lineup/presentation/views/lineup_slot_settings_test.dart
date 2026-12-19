import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/lineup/data/repositories/fake_lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/lineup/presentation/view_models/lineup_view_models.dart';
import 'package:highfive/features/lineup/presentation/views/lineup_view.dart';
import 'package:highfive/features/lineup/presentation/views/setlist_view.dart';
import 'package:highfive/features/lineup/presentation/widgets/song_add_sheet.dart';
import 'package:highfive/features/lineup/presentation/widgets/lineup_slot_settings.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

class _Repository extends FakeLineupRepository {
  final writes = <List<int>>[];
  bool removed = false;
  bool editRevoked = false;

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) async {
    final setlist = await super.getSetlist(concertId, bandId);
    return editRevoked ? setlist.copyWith(canEdit: false) : setlist;
  }

  int reads = 0;

  @override
  Future<Lineup> getLineup(int concertId) async {
    reads++;
    final lineup = await super.getLineup(concertId);
    return removed
        ? lineup.copyWith(
            teams: lineup.teams
                .where((team) => team.band.bandId != 12)
                .toList(),
          )
        : lineup;
  }

  @override
  Future<void> saveLineup(int concertId, List<int> bandIds) async {
    writes.add(List.of(bandIds));
    await super.saveLineup(concertId, bandIds);
  }
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Repository repository,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [lineupRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: LineupView(concertId: 1, onOpenSetlist: (_) async {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(tester.element(find.byType(LineupView)));
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

Future<void> _select(WidgetTester tester, int target, int bandId) async {
  await _tap(tester, LineupView.positionKey(target));
  await _tap(tester, LineupSlotSettings.pickerKey);
  await _tap(tester, LineupSlotSettings.optionKey(bandId));
  await _tap(tester, LineupSlotSettings.loadKey);
}

void main() {
  testWidgets('순서 선택 내용과 저장 버튼의 오른쪽 여백이 일치한다', (tester) async {
    await _open(tester, _Repository());
    await _tap(tester, LineupView.positionKey(1));
    tester.view
      ..physicalSize = const Size(466, 678)
      ..padding = const FakeViewPadding(right: 84, bottom: 34);
    addTearDown(tester.view.resetPadding);
    await tester.pumpAndSettle();
    final list = find.descendant(
      of: find.byType(LineupSlotSettings),
      matching: find.byType(ListView),
    );
    expect(tester.getRect(list).right, 382);
    final button = tester.getRect(find.byKey(LineupSlotSettings.saveKey));
    expect(button.right, 362);
    expect(button.bottom, lessThanOrEqualTo(644));
  });

  testWidgets('낮은 화면에서 밴드 목록만 스크롤하고 불러오기는 안전 영역 안에 둔다', (tester) async {
    await _open(tester, _Repository());
    await _tap(tester, LineupView.positionKey(1));
    await _tap(tester, LineupSlotSettings.pickerKey);
    const safe = FakeViewPadding(right: 84, bottom: 34);
    tester.view
      ..physicalSize = const Size(600, 360)
      ..padding = safe
      ..viewPadding = safe;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    await tester.pumpAndSettle();

    final load = find.byKey(LineupSlotSettings.loadKey);
    final before = tester.getRect(load);
    expect(before.right, lessThanOrEqualTo(600 - safe.right));
    expect(before.bottom, lessThanOrEqualTo(360 - safe.bottom));
    await _tap(tester, LineupSlotSettings.optionKey(12));
    expect(tester.getRect(load), before);
    expect(tester.widget<AppButton>(load).onPressed, isNotNull);
    await _tap(tester, LineupSlotSettings.loadKey);
    expect(load, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('길게 누르지 않고 카드를 스크롤하면 순서를 저장하지 않는다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await tester.drag(
      find.byKey(LineupView.dragHandleKey(3)),
      const Offset(0, 160),
    );
    await tester.pumpAndSettle();
    expect(repository.writes, isEmpty);
  });

  testWidgets('밴드를 선택한 뒤 취소하면 순서 쓰기가 없다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _select(tester, 1, 12);
    expect(repository.writes, isEmpty);
    await _tap(tester, LineupSlotSettings.backKey);
    expect(repository.writes, isEmpty);
    expect(
      (await repository.getLineup(1)).teams.map((team) => team.band.bandId),
      [3, 7, 12],
    );
  });

  testWidgets('슬롯에서 내 팀의 곡을 추가해도 순서 저장은 별개다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _select(tester, 1, 3);
    await _tap(tester, LineupSlotSettings.editSetlistKey);
    expect(find.byKey(SongAddSheet.sheetKey), findsOneWidget);
    await tester.enterText(find.byKey(SongAddSheet.queryKey), 'Wonderwall');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    await _tap(tester, SongAddSheet.resultAddKey(0));
    Navigator.of(tester.element(find.byKey(SongAddSheet.sheetKey))).pop();
    await tester.pumpAndSettle();
    await _tap(tester, SetlistView.doneKey);
    expect(find.byType(LineupSlotSettings), findsOneWidget);
    expect(find.text('Wonderwall'), findsOneWidget);
    await _tap(tester, LineupSlotSettings.editSetlistKey);
    expect(find.byKey(SetlistView.removeKey(0)), findsOneWidget);
    await _tap(tester, SetlistView.removeKey(0));
    await _tap(tester, SetlistView.backKey);
    expect(find.text('Wonderwall'), findsOneWidget);
    await _tap(tester, LineupSlotSettings.backKey);
    expect(repository.writes, isEmpty);
    expect(
      (await repository.getSetlist(1, 3)).songs.single.songTitle,
      'Wonderwall',
    );
  });

  testWidgets('다른 팀을 선택하면 셋리스트는 표시하고 곡 편집은 숨긴다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    await _select(tester, 1, 3);
    expect(find.byKey(LineupSlotSettings.editSetlistKey), findsOneWidget);
    await _tap(tester, LineupSlotSettings.pickerKey);
    await _tap(tester, LineupSlotSettings.optionKey(7));
    await _tap(tester, LineupSlotSettings.loadKey);
    expect(find.textContaining('Wonderwall'), findsOneWidget);
    expect(find.byKey(LineupSlotSettings.editSetlistKey), findsNothing);
    expect(repository.writes, isEmpty);
  });

  testWidgets('선택된 주최 밴드의 편집 권한이 회수되면 열린 편집 초안을 닫는다', (tester) async {
    final repository = _Repository();
    final container = await _open(tester, repository);
    await _select(tester, 1, 3);
    await _tap(tester, LineupSlotSettings.editSetlistKey);
    Navigator.of(tester.element(find.byKey(SongAddSheet.sheetKey))).pop();
    await tester.pumpAndSettle();
    expect(find.byKey(SetlistView.doneKey), findsOneWidget);
    repository.editRevoked = true;
    await container
        .read(setlistProvider((concertId: 1, bandId: 3)).notifier)
        .refresh();
    await tester.pumpAndSettle();
    expect(find.byKey(SetlistView.doneKey), findsNothing);
    expect(find.byKey(SetlistView.emptyAddKey), findsNothing);
    await _tap(tester, SetlistView.backKey);
    expect(find.byKey(LineupSlotSettings.editSetlistKey), findsNothing);
    expect(repository.writes, isEmpty);
  });

  for (final move in [
    (target: 0, band: 12, order: [12, 3, 7]),
    (target: 2, band: 3, order: [7, 12, 3]),
  ]) {
    testWidgets('저장은 기존 밴드 ${move.band}를 ${move.target} 위치로 옮기고 전원을 보존한다', (
      tester,
    ) async {
      final repository = _Repository();
      await _open(tester, repository);
      await _select(tester, move.target, move.band);
      await _tap(tester, LineupSlotSettings.saveKey);
      expect(repository.writes, [move.order]);
      expect(
        (await repository.getLineup(1)).teams.map((team) => team.band.bandId),
        move.order,
      );
      expect(find.byKey(LineupView.emptySlotKey), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('320 폭에서 선택 전 불러오기는 비활성이고 바깥 탭은 선택 없이 닫힌다', (tester) async {
    final repository = _Repository();
    await _open(tester, repository);
    tester.view.physicalSize = const Size(320, 568);
    await tester.pumpAndSettle();
    await _tap(tester, LineupView.positionKey(1));
    await _tap(tester, LineupSlotSettings.pickerKey);
    AppButton load() =>
        tester.widget<AppButton>(find.byKey(LineupSlotSettings.loadKey));
    expect(load().onPressed, isNull);
    await tester.ensureVisible(find.byKey(LineupSlotSettings.optionKey(12)));
    await tester.tap(find.byKey(LineupSlotSettings.optionKey(12)));
    await tester.pumpAndSettle();
    expect(load().onPressed, isNotNull);
    // 시트 바깥(배리어)을 누르면 불러오기 없이 닫히고 저장은 여전히 비활성이다.
    await tester.tapAt(const Offset(160, 20));
    await tester.pumpAndSettle();
    expect(find.byKey(LineupSlotSettings.loadKey), findsNothing);
    expect(
      tester
          .widget<AppButton>(find.byKey(LineupSlotSettings.saveKey))
          .onPressed,
      isNull,
    );
    expect(repository.writes, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final membershipChanged in [false, true]) {
    testWidgets(
      '선택 중 ${membershipChanged ? '팀 구성' : '순서'}이 바뀌면 저장을 취소하고 다시 읽는다',
      (tester) async {
        final repository = _Repository();
        final container = await _open(tester, repository);
        await _select(tester, 1, 12);
        if (membershipChanged) {
          repository.removed = true;
        } else {
          await repository.saveLineup(1, [7, 3, 12]);
          repository.writes.clear();
        }
        await container.read(lineupProvider(1).notifier).refresh();
        await tester.pumpAndSettle();
        final reads = repository.reads;
        await _tap(tester, LineupSlotSettings.saveKey);
        expect(repository.writes, isEmpty);
        expect(repository.reads, reads + 1);
        expect(find.byType(LineupSlotSettings), findsNothing);
      },
    );
  }
}

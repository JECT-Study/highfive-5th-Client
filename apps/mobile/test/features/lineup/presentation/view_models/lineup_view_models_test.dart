import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/lineup/data/repositories/lineup_repository.dart';
import 'package:highfive/features/lineup/models/lineup.dart';
import 'package:highfive/features/lineup/presentation/providers/lineup_providers.dart';
import 'package:highfive/features/lineup/presentation/view_models/lineup_view_models.dart';

const _band = LineupBand(
  bandId: 10,
  name: 'A',
  profileImageUrl: null,
  genres: [],
  memberCount: 3,
);
const _song = LineupSong(
  type: SongType.original,
  trackId: null,
  songTitle: 'Original',
  artist: 'A',
  durationSeconds: null,
  albumImageUrl: null,
  externalUrl: null,
);

Lineup _lineup(List<int> ids) => Lineup(
  teams: [
    for (final id in ids)
      LineupTeam(
        concertTeamId: id + 100,
        lineupOrder: ids.indexOf(id) + 1,
        isHost: id == 10,
        band: LineupBand(
          bandId: id,
          name: '$id',
          profileImageUrl: null,
          genres: const [],
          memberCount: 3,
        ),
        setlistPreview: const [],
        setlistTotalCount: 0,
      ),
  ],
  emptySlotCount: 2,
);

class _Repository implements LineupRepository {
  @override
  bool supportsManualCovers(int concertId) => false;

  @override
  bool supportsEditing(int concertId, {int? bandId}) => editingEnabled;

  bool editingEnabled = true;

  Lineup lineup = _lineup([10, 20, 30]);
  BandSetlist setlist = const BandSetlist(
    isHost: true,
    canEdit: true,
    band: _band,
    songs: [],
  );
  Object? loadError;
  Object? saveError;
  Completer<void>? saveGate;
  Completer<void>? lineupSaveGate;
  Completer<Lineup>? loadGate;
  Completer<void>? lineupLoadStarted;
  int lineupLoads = 0;
  int setlistLoads = 0;
  final orders = <(int, List<int>)>[];
  final setlists = <(int, int, List<LineupSong>)>[];
  final searches = <String>[];

  @override
  Future<Lineup> getLineup(int concertId) async {
    lineupLoads++;
    lineupLoadStarted?.complete();
    lineupLoadStarted = null;
    if (loadError case final error?) throw error;
    return loadGate?.future ?? lineup;
  }

  @override
  Future<void> saveLineup(int concertId, List<int> bandIds) async {
    orders.add((concertId, bandIds));
    if (saveError case final error?) throw error;
    await (lineupSaveGate ?? saveGate)?.future;
  }

  @override
  Future<BandSetlist> getSetlist(int concertId, int bandId) async {
    setlistLoads++;
    if (loadError case final error?) throw error;
    return setlist;
  }

  @override
  Future<void> saveSetlist(
    int concertId,
    int bandId,
    List<LineupSong> songs,
  ) async {
    setlists.add((concertId, bandId, songs));
    if (saveError case final error?) throw error;
    await saveGate?.future;
  }

  @override
  Future<List<LineupSong>> searchSongs(int concertId, String keyword) async {
    searches.add(keyword);
    if (loadError case final error?) throw error;
    return [_song];
  }
}

ProviderContainer _container(_Repository repository) {
  final container = ProviderContainer(
    overrides: [lineupRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  const key = (concertId: 1, bandId: 10);

  test('목업 세션의 라인업과 셋리스트는 같은 세션 저장소에서 조회한다', () async {
    final live = _Repository();
    final preview = _Repository();
    final root = _container(live);
    final session = ProviderContainer(
      parent: root,
      overrides: [lineupRepositoryProvider.overrideWithValue(preview)],
    );
    addTearDown(session.dispose);

    session.listen(lineupProvider(1), (_, _) {});
    session.listen(setlistProvider(key), (_, _) {});
    session.listen(songSearchProvider((concertId: 1, keyword: '곡')), (_, _) {});
    await session.read(lineupProvider(1).future);
    await session.read(setlistProvider(key).future);
    await session.read(songSearchProvider((concertId: 1, keyword: '곡')).future);

    expect(preview.lineupLoads, 1);
    expect(preview.setlistLoads, 1);
    expect(preview.searches, ['곡']);
    expect(live.lineupLoads, 0);
    expect(live.setlistLoads, 0);
    expect(live.searches, isEmpty);
  });

  test('조회 전용 공연에 순서 변경 명령을 보내도 저장하지 않는다', () async {
    final repository = _Repository()..editingEnabled = false;
    final container = _container(repository);
    container.listen(lineupProvider(1), (_, _) {});
    await container.read(lineupProvider(1).future);

    await container.read(lineupProvider(1).notifier).reorder(0, 1);

    expect(repository.orders, isEmpty);
    expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
  });

  for (final reorderFails in [false, true]) {
    for (final setlistFirst in [false, true]) {
      test('overlapping saves release lineup lock: '
          'reorderFails=$reorderFails, setlistFirst=$setlistFirst', () async {
        final gate = Completer<void>();
        final repository = _Repository()..lineupSaveGate = gate;
        final container = _container(repository);
        container.listen(lineupProvider(1), (_, _) {});
        container.listen(setlistProvider(key), (_, _) {});
        await container.read(lineupProvider(1).future);
        await container.read(setlistProvider(key).future);
        final reorder = container
            .read(lineupProvider(1).notifier)
            .reorder(0, 1);
        expect(container.read(lineupWriteProvider(1)).isSaving, isTrue);

        Future<void> finishReorder() async {
          if (reorderFails) {
            gate.completeError(const NetworkException());
          } else {
            gate.complete();
          }
          await reorder;
        }

        Future<void> finishSetlist() async {
          repository.lineup = repository.lineup.copyWith(
            teams: [
              repository.lineup.teams.first.copyWith(
                setlistPreview: ['Updated'],
                setlistTotalCount: 1,
              ),
              ...repository.lineup.teams.skip(1),
            ],
          );
          expect(
            await container.read(setlistProvider(key).notifier).save([_song]),
            isTrue,
          );
        }

        if (setlistFirst) {
          await finishSetlist();
          // Force any invalidated provider to rebuild before reorder finishes.
          await container.read(lineupProvider(1).future);
          await finishReorder();
        } else {
          await finishReorder();
          await finishSetlist();
        }
        final latest = await container.read(lineupProvider(1).future);
        expect(latest.teams.first.setlistPreview, ['Updated']);
        expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
        expect(
          container.read(lineupWriteProvider(1)).error,
          reorderFails ? isA<NetworkException>() : isNull,
        );
        repository.lineupSaveGate = null;
        await container.read(lineupProvider(1).notifier).reorder(1, 0);
        expect(repository.orders, hasLength(2));
      });
    }
  }

  test(
    'setlist completion during reorder GET fetches the newer preview',
    () async {
      final repository = _Repository();
      final container = _container(repository);
      container.listen(lineupProvider(1), (_, _) {});
      container.listen(setlistProvider(key), (_, _) {});
      final stale = await container.read(lineupProvider(1).future);
      await container.read(setlistProvider(key).future);
      final oldResponse = Completer<Lineup>();
      final loadStarted = Completer<void>();
      repository
        ..loadGate = oldResponse
        ..lineupLoadStarted = loadStarted;
      final reorder = container.read(lineupProvider(1).notifier).reorder(0, 1);
      await loadStarted.future;
      repository
        ..loadGate = null
        ..lineup = stale.copyWith(
          teams: [
            stale.teams.first.copyWith(setlistPreview: ['Newer']),
            ...stale.teams.skip(1),
          ],
        );
      expect(
        await container.read(setlistProvider(key).notifier).save([_song]),
        isTrue,
      );
      oldResponse.complete(stale);
      await reorder;
      expect(
        container.read(lineupProvider(1)).value!.teams.first.setlistPreview,
        ['Newer'],
      );
      expect(repository.lineupLoads, 3);
      expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
    },
  );

  test('lineup load failure can retry and refresh', () async {
    final repository = _Repository()..loadError = const NetworkException();
    final container = _container(repository);
    container.listen(lineupProvider(1), (_, _) {});
    await expectLater(
      container.read(lineupProvider(1).future),
      throwsA(isA<NetworkException>()),
    );
    repository.loadError = null;
    container.read(lineupProvider(1).notifier).retry();
    expect(await container.read(lineupProvider(1).future), repository.lineup);
    repository.lineup = _lineup([30, 10, 20]);
    await container.read(lineupProvider(1).notifier).refresh();
    expect(container.read(lineupProvider(1)).value, repository.lineup);
    expect(repository.lineupLoads, 3);
  });

  test(
    'final reorder indices send all joined bands and refresh once',
    () async {
      final repository = _Repository()..saveGate = Completer<void>();
      final container = _container(repository);
      container.listen(lineupProvider(1), (_, _) {});
      await container.read(lineupProvider(1).future);
      final notifier = container.read(lineupProvider(1).notifier);
      final pending = notifier.reorder(0, 2);
      expect(container.read(lineupWriteProvider(1)).isSaving, isTrue);
      await notifier.reorder(1, 0);
      await notifier.refresh();
      repository.lineup = _lineup([20, 30, 10]);
      repository.saveGate!.complete();
      await pending;
      expect(repository.orders, hasLength(1));
      expect(repository.orders.single.$1, 1);
      expect(repository.orders.single.$2, [20, 30, 10]);
      expect(repository.lineupLoads, 2);
      expect(container.read(lineupProvider(1)).value, repository.lineup);
      expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
      await notifier.reorder(-1, 0);
      await notifier.reorder(0, 3);
      await notifier.reorder(1, 1);
      expect(repository.orders, hasLength(1));
    },
  );

  test(
    'reorder failure retains data, releases lock and permits retry',
    () async {
      final repository = _Repository()..saveError = const NetworkException();
      final container = _container(repository);
      container.listen(lineupProvider(1), (_, _) {});
      final initial = await container.read(lineupProvider(1).future);
      final notifier = container.read(lineupProvider(1).notifier);
      await notifier.reorder(2, 0);
      expect(container.read(lineupProvider(1)).value, initial);
      expect(
        container.read(lineupWriteProvider(1)).error,
        isA<NetworkException>(),
      );
      expect(repository.lineupLoads, 1);
      repository.saveError = null;
      await notifier.reorder(2, 0);
      expect(repository.orders.last.$2, [30, 10, 20]);
      expect(container.read(lineupWriteProvider(1)).error, isNull);
    },
  );

  test('409 message precedes refresh and survives refresh failure', () async {
    final repository = _Repository()
      ..saveError = const ApiException(statusCode: 409, code: 'CONCERT_014');
    final container = _container(repository);
    container.listen(lineupProvider(1), (_, _) {});
    final initial = await container.read(lineupProvider(1).future);
    repository.loadGate = Completer<Lineup>();
    final pending = container.read(lineupProvider(1).notifier).reorder(0, 1);
    // The load gate starts only after the conflict has been reported.
    final announced = Completer<void>();
    container.listen(lineupWriteProvider(1), (_, next) {
      if (next.message != null && !announced.isCompleted) announced.complete();
    });
    await announced.future;
    expect(container.read(lineupWriteProvider(1)).isSaving, isTrue);
    repository.loadGate!.completeError(const NetworkException());
    await pending;
    expect(container.read(lineupProvider(1)).hasError, isTrue);
    expect(container.read(lineupProvider(1)).value, initial);
    expect(container.read(lineupWriteProvider(1)).message, isNotEmpty);
    expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
    repository.loadGate = null;
    container.read(lineupProvider(1).notifier).retry();
    await container.read(lineupProvider(1).future);
  });

  test('순서 저장 권한이 없어지면 이전 목록을 숨기고 새 권한으로 다시 조회한다', () async {
    const forbidden = ApiException(statusCode: 403, code: 'AUTH_005');
    final repository = _Repository()..saveError = forbidden;
    final container = _container(repository);
    container.listen(lineupProvider(1), (_, _) {});
    await container.read(lineupProvider(1).future);
    repository.loadGate = Completer<Lineup>();
    final started = repository.lineupLoadStarted = Completer<void>();
    final notifier = container.read(lineupProvider(1).notifier);
    final pending = notifier.reorder(0, 1);
    await started.future;
    expect(container.read(lineupProvider(1)).error, same(forbidden));
    await notifier.reorder(0, 1);
    repository.loadGate!.completeError(forbidden);
    await pending;
    expect(repository.orders, hasLength(1));
    expect(repository.lineupLoads, 2);
    expect(container.read(lineupProvider(1)).hasError, isTrue);
  });

  test('setlist load failure retries and canEdit blocks writes', () async {
    final repository = _Repository()..loadError = const NetworkException();
    final container = _container(repository);
    container.listen(setlistProvider(key), (_, _) {});
    await expectLater(
      container.read(setlistProvider(key).future),
      throwsA(isA<NetworkException>()),
    );
    repository
      ..loadError = null
      ..setlist = const BandSetlist(
        isHost: false,
        canEdit: false,
        band: _band,
        songs: [],
      );
    container.read(setlistProvider(key).notifier).retry();
    await container.read(setlistProvider(key).future);
    expect(
      await container.read(setlistProvider(key).notifier).save([_song]),
      isFalse,
    );
    expect(repository.setlists, isEmpty);
  });

  test(
    'validation failure retains data and retry submits one snapshot',
    () async {
      final repository = _Repository()
        ..saveError = const ApiException(statusCode: 400, code: 'COMMON_004');
      final container = _container(repository);
      container.listen(setlistProvider(key), (_, _) {});
      final previous = await container.read(setlistProvider(key).future);
      final notifier = container.read(setlistProvider(key).notifier);
      expect(await notifier.save([_song]), isFalse);
      expect(container.read(setlistProvider(key)).value, previous);
      expect(
        container.read(setlistWriteProvider(key)).error,
        isA<ApiException>(),
      );
      repository
        ..saveError = null
        ..saveGate = Completer<void>();
      final draft = [_song];
      final pending = notifier.save(draft);
      draft.clear();
      expect(await notifier.save([]), isFalse);
      expect(container.read(setlistWriteProvider(key)).isSaving, isTrue);
      repository.setlist = repository.setlist.copyWith(
        songs: [_song.copyWith(externalUrl: 'https://music.example/track')],
      );
      repository.saveGate!.complete();
      expect(await pending, isTrue);
      expect(repository.setlists, hasLength(2));
      expect(repository.setlists.last.$1, 1);
      expect(repository.setlists.last.$2, 10);
      expect(repository.setlists.last.$3, [_song]);
      expect(
        container.read(setlistProvider(key)).value!.songs.single.externalUrl,
        'https://music.example/track',
      );
      expect(container.read(setlistWriteProvider(key)).error, isNull);
    },
  );

  test(
    'setlist save refreshes lineup preview and isolates family keys',
    () async {
      final repository = _Repository();
      final container = _container(repository);
      const other = (concertId: 2, bandId: 10);
      container.listen(lineupProvider(1), (_, _) {});
      container.listen(lineupProvider(2), (_, _) {});
      container.listen(setlistProvider(key), (_, _) {});
      container.listen(setlistProvider(other), (_, _) {});
      await Future.wait([
        container.read(lineupProvider(1).future),
        container.read(lineupProvider(2).future),
        container.read(setlistProvider(key).future),
        container.read(setlistProvider(other).future),
      ]);
      repository.saveGate = Completer<void>();
      final pending = container.read(setlistProvider(key).notifier).save([
        _song,
      ]);
      expect(container.read(setlistWriteProvider(other)).isSaving, isFalse);
      repository.saveGate!.complete();
      expect(await pending, isTrue);
      await container.read(lineupProvider(1).future);
      expect(repository.lineupLoads, 3);
      expect(container.read(setlistProvider(other)).value!.songs, isEmpty);
      await container.read(setlistProvider(other).notifier).refresh();
      expect(repository.setlistLoads, 4);
    },
  );

  test('저장 응답 유실 시 명시적인 재조회 전까지 같은 초안을 재전송하지 않는다', () async {
    final repository = _Repository()..saveError = const NetworkException();
    final container = _container(repository);
    container.listen(setlistProvider(key), (_, _) {});
    await container.read(setlistProvider(key).future);
    final vm = container.read(setlistProvider(key).notifier);
    expect(await vm.save([_song]), isFalse);
    expect(container.read(setlistProvider(key)).hasError, isTrue);
    expect(await vm.save([_song]), isFalse);
    repository.setlist = repository.setlist.copyWith(songs: [_song]);
    vm.retry();
    expect((await container.read(setlistProvider(key).future)).songs, [_song]);
    expect(repository.setlists, hasLength(1));
  });

  for (final denied in [
    const ApiException(statusCode: 403, code: 'AUTH_005'),
    const ApiException(statusCode: 409, code: 'CONCERT_016'),
  ]) {
    test('편집 중 ${denied.code} 거절 시 최신 권한을 조회하고 재저장을 막는다', () async {
      final repository = _Repository()..saveError = denied;
      final container = _container(repository);
      container.listen(setlistProvider(key), (_, _) {});
      await container.read(setlistProvider(key).future);
      repository.setlist = repository.setlist.copyWith(canEdit: false);
      final vm = container.read(setlistProvider(key).notifier);
      expect(await vm.save([_song]), isFalse);
      expect(container.read(setlistProvider(key)).value!.canEdit, isFalse);
      expect(await vm.save([_song]), isFalse);
      expect(repository.setlists, hasLength(1));
    });
  }

  test(
    'successful PUT then failed GET requires reload without resending',
    () async {
      final repository = _Repository()..saveGate = Completer<void>();
      final container = _container(repository);
      container.listen(setlistProvider(key), (_, _) {});
      await container.read(setlistProvider(key).future);
      final notifier = container.read(setlistProvider(key).notifier);
      final pending = notifier.save([_song]);
      repository.loadError = const NetworkException();
      repository.saveGate!.complete();
      expect(await pending, isFalse);
      expect(container.read(setlistProvider(key)).hasError, isTrue);
      expect(
        container.read(setlistProvider(key)).unwrapPrevious().value,
        isNull,
      );
      expect(container.read(setlistWriteProvider(key)).message, isNotEmpty);
      expect(await notifier.save([_song]), isFalse);
      expect(repository.setlists, hasLength(1));
      repository
        ..loadError = null
        ..setlist = repository.setlist.copyWith(songs: [_song]);
      notifier.retry();
      expect((await container.read(setlistProvider(key).future)).songs, [
        _song,
      ]);
      expect(repository.setlists, hasLength(1));
    },
  );

  test('disposed writes do not refresh or publish late results', () async {
    final repository = _Repository()..saveGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [lineupRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(lineupProvider(1), (_, _) {});
    container.listen(setlistProvider(key), (_, _) {});
    await container.read(lineupProvider(1).future);
    await container.read(setlistProvider(key).future);
    final lineupWrite = container
        .read(lineupProvider(1).notifier)
        .reorder(0, 1);
    final setlistWrite = container.read(setlistProvider(key).notifier).save([
      _song,
    ]);
    container.dispose();
    repository.saveGate!.complete();
    await lineupWrite;
    expect(await setlistWrite, isFalse);
    expect(repository.lineupLoads, 1);
  });

  test(
    'repository replacement discards old write response and resets lock',
    () async {
      final old = _Repository()..saveGate = Completer<void>();
      final container = _container(old);
      container.listen(lineupProvider(1), (_, _) {});
      container.listen(setlistProvider(key), (_, _) {});
      await container.read(lineupProvider(1).future);
      await container.read(setlistProvider(key).future);
      final pending = container.read(lineupProvider(1).notifier).reorder(0, 1);
      final setlistPending = container.read(setlistProvider(key).notifier).save(
        [_song],
      );
      final replacement = _Repository()..lineup = _lineup([30, 20, 10]);
      container.updateOverrides([
        lineupRepositoryProvider.overrideWithValue(replacement),
      ]);
      await container.read(lineupProvider(1).future);
      await container.read(setlistProvider(key).future);
      expect(container.read(lineupWriteProvider(1)).isSaving, isFalse);
      expect(container.read(setlistWriteProvider(key)).isSaving, isFalse);
      old.saveGate!.complete();
      await pending;
      expect(await setlistPending, isFalse);
      expect(container.read(lineupProvider(1)).value, replacement.lineup);
      expect(container.read(setlistProvider(key)).value!.songs, isEmpty);
      expect(old.lineupLoads, 1);
    },
  );

  test(
    'search trims input, isolates keywords and retries failed lookup',
    () async {
      final repository = _Repository();
      final container = _container(repository);
      container.listen(
        songSearchProvider((concertId: 1, keyword: '  ')),
        (_, _) {},
      );
      expect(
        await container.read(
          songSearchProvider((concertId: 1, keyword: '  ')).future,
        ),
        isEmpty,
      );
      expect(repository.searches, isEmpty);
      container.listen(
        songSearchProvider((concertId: 1, keyword: ' A ')),
        (_, _) {},
      );
      container.listen(
        songSearchProvider((concertId: 1, keyword: 'B')),
        (_, _) {},
      );
      expect(
        await container.read(
          songSearchProvider((concertId: 1, keyword: ' A ')).future,
        ),
        [_song],
      );
      expect(
        await container.read(
          songSearchProvider((concertId: 1, keyword: 'B')).future,
        ),
        [_song],
      );
      expect(repository.searches, ['A', 'B']);
      repository.loadError = const NetworkException();
      container.invalidate(songSearchProvider((concertId: 1, keyword: 'B')));
      await expectLater(
        container.read(songSearchProvider((concertId: 1, keyword: 'B')).future),
        throwsA(isA<NetworkException>()),
      );
      expect(
        container
            .read(songSearchProvider((concertId: 1, keyword: ' A ')))
            .value,
        [_song],
      );
      repository.loadError = null;
      container.invalidate(songSearchProvider((concertId: 1, keyword: 'B')));
      expect(
        await container.read(
          songSearchProvider((concertId: 1, keyword: 'B')).future,
        ),
        [_song],
      );
    },
  );
}

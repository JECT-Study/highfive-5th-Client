import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../models/lineup.dart';
import '../providers/lineup_providers.dart';

typedef SetlistKey = ({int concertId, int bandId});

/// 조회 데이터는 유지하면서 저장 버튼과 오류 안내를 별도로 갱신한다.
class LineupWriteState {
  const LineupWriteState({this.isSaving = false, this.error, this.message});

  final bool isSaving;
  final Object? error;
  final String? message;
}

class LineupWriteNotifier extends Notifier<LineupWriteState> {
  @override
  LineupWriteState build() {
    ref.watch(lineupRepositoryProvider);
    return const LineupWriteState();
  }

  void update(LineupWriteState value) => state = value;
}

final lineupWriteProvider = NotifierProvider.autoDispose
    .family<LineupWriteNotifier, LineupWriteState, int>(
      (_) => LineupWriteNotifier(),
      dependencies: [lineupRepositoryProvider],
    );

final setlistWriteProvider = NotifierProvider.autoDispose
    .family<LineupWriteNotifier, LineupWriteState, SetlistKey>(
      (_) => LineupWriteNotifier(),
      dependencies: [lineupRepositoryProvider],
    );

final lineupProvider = AsyncNotifierProvider.autoDispose
    .family<LineupViewModel, Lineup, int>(
      LineupViewModel.new,
      dependencies: [lineupRepositoryProvider, lineupWriteProvider],
      retry: (_, _) => null,
    );

class LineupViewModel extends AsyncNotifier<Lineup> {
  LineupViewModel(this.concertId);

  final int concertId;
  bool _refreshRequested = false;

  @override
  Future<Lineup> build() {
    _refreshRequested = false;
    ref.watch(lineupWriteProvider(concertId).notifier);
    return ref.watch(lineupRepositoryProvider).getLineup(concertId);
  }

  void retry() {
    if (!ref.read(lineupWriteProvider(concertId)).isSaving) {
      ref.invalidateSelf();
    }
  }

  Future<void> refresh() async {
    if (ref.read(lineupWriteProvider(concertId)).isSaving) return;
    ref.invalidateSelf();
    await future;
  }

  /// 재정렬 중인 Ref는 유지하고, 저장 완료 후 미리보기도 함께 갱신한다.
  void refreshAfterSetlistSave() {
    if (ref.read(lineupWriteProvider(concertId)).isSaving) {
      _refreshRequested = true;
    } else {
      ref.invalidateSelf();
    }
  }

  /// newIndex는 항목을 제거한 뒤의 최종 위치다. 빈 슬롯은 저장하지 않는다.
  Future<void> reorder(int oldIndex, int newIndex) async {
    final repository = ref.read(lineupRepositoryProvider);
    if (!repository.supportsEditing(concertId)) return;
    final current = state.value;
    final write = ref.read(lineupWriteProvider(concertId).notifier);
    if (current == null ||
        state.hasError ||
        state.isLoading ||
        ref.read(lineupWriteProvider(concertId)).isSaving) {
      return;
    }
    final teams = [...current.teams];
    if (oldIndex < 0 ||
        oldIndex >= teams.length ||
        newIndex < 0 ||
        newIndex >= teams.length ||
        oldIndex == newIndex) {
      return;
    }
    teams.insert(newIndex, teams.removeAt(oldIndex));
    final operationRef = ref;
    write.update(const LineupWriteState(isSaving: true));
    Object? saveError;
    var forbidden = false;
    try {
      await repository.saveLineup(concertId, [
        for (final team in teams) team.band.bandId,
      ]);
    } catch (error, stack) {
      if (!operationRef.mounted) return;
      saveError = error;
      if (error is ApiException && error.statusCode == 403) {
        forbidden = true;
        state = AsyncError<Lineup>(error, stack);
      }
    }
    if (!operationRef.mounted) return;
    final conflict =
        saveError is ApiException && saveError.code == 'CONCERT_014';
    final message = conflict ? '라인업이 변경되었습니다. 최신 정보를 확인해 주세요.' : null;
    // 409 안내를 먼저 전달하고, 저장 잠금을 유지한 채 최신 목록을 받는다.
    write.update(
      LineupWriteState(isSaving: true, error: saveError, message: message),
    );
    if (saveError == null || conflict || forbidden || _refreshRequested) {
      do {
        _refreshRequested = false;
        try {
          final latest = await repository.getLineup(concertId);
          if (!operationRef.mounted) return;
          state = AsyncData(latest);
        } catch (error, stack) {
          if (!operationRef.mounted) return;
          state = AsyncError<Lineup>(error, stack);
          saveError ??= error;
          break;
        }
      } while (_refreshRequested);
    }
    if (!operationRef.mounted) return;
    write.update(LineupWriteState(error: saveError, message: message));
  }
}

final setlistProvider = AsyncNotifierProvider.autoDispose
    .family<SetlistViewModel, BandSetlist, SetlistKey>(
      SetlistViewModel.new,
      dependencies: [
        lineupRepositoryProvider,
        setlistWriteProvider,
        lineupProvider,
      ],
      retry: (_, _) => null,
    );

class SetlistViewModel extends AsyncNotifier<BandSetlist> {
  SetlistViewModel(this.key);

  final SetlistKey key;

  @override
  Future<BandSetlist> build() {
    ref.watch(setlistWriteProvider(key).notifier);
    final repository = ref.watch(lineupRepositoryProvider);
    if (!repository.supportsEditing(key.concertId, bandId: key.bandId)) {
      throw const ApiException(statusCode: 404, code: 'CONCERT_007');
    }
    return repository.getSetlist(key.concertId, key.bandId);
  }

  void retry() {
    if (!ref.read(setlistWriteProvider(key)).isSaving) ref.invalidateSelf();
  }

  Future<void> refresh() async {
    if (ref.read(setlistWriteProvider(key)).isSaving) return;
    ref.invalidateSelf();
    await future;
  }

  Future<bool> save(List<LineupSong> songs) async {
    final repository = ref.read(lineupRepositoryProvider);
    final current = state.value;
    if (current == null ||
        state.hasError ||
        state.isLoading ||
        !repository.supportsEditing(key.concertId, bandId: key.bandId) ||
        !current.canEdit ||
        ref.read(setlistWriteProvider(key)).isSaving) {
      return false;
    }
    final submitted = List<LineupSong>.unmodifiable(songs);
    final write = ref.read(setlistWriteProvider(key).notifier);
    final operationRef = ref;
    write.update(const LineupWriteState(isSaving: true));
    try {
      await repository.saveSetlist(key.concertId, key.bandId, submitted);
    } catch (error, stack) {
      if (!operationRef.mounted) return false;
      // 확정된 입력 오류만 초안을 유지한다. 쓰기 결과가 불명확하면 전체 교체를 재전송하지 않는다.
      if (error is ApiException && error.statusCode == 400) {
        write.update(LineupWriteState(error: error));
        return false;
      }
      if (error is ApiException &&
          (error.statusCode == 403 || error.code == 'CONCERT_016')) {
        try {
          final latest = await repository.getSetlist(key.concertId, key.bandId);
          if (!operationRef.mounted) return false;
          state = AsyncData(latest);
        } catch (readError, readStack) {
          if (!operationRef.mounted) return false;
          state = AsyncError(readError, readStack);
        }
        write.update(LineupWriteState(error: error));
      } else {
        state = AsyncError(error, stack);
        write.update(
          LineupWriteState(
            error: error,
            message: '저장 결과를 확인할 수 없어요. 셋리스트를 다시 불러와 주세요.',
          ),
        );
        ref
            .read(lineupProvider(key.concertId).notifier)
            .refreshAfterSetlistSave();
      }
      return false;
    }
    if (!operationRef.mounted) return false;
    ref.read(lineupProvider(key.concertId).notifier).refreshAfterSetlistSave();
    // 저장은 완료됐다. 서버가 생성한 외부 링크까지 다시 조회한다.
    // 이 GET만 실패하면 이전 편집본으로 PUT을 재전송할 수 없게 한다.
    try {
      final latest = await repository.getSetlist(key.concertId, key.bandId);
      if (!operationRef.mounted) return false;
      state = AsyncData(latest);
    } catch (error, stack) {
      if (!operationRef.mounted) return false;
      state = AsyncError(error, stack);
      write.update(
        LineupWriteState(
          error: error,
          message: '저장되었습니다. 목록을 불러오지 못했습니다. 다시 불러와 주세요.',
        ),
      );
      return false;
    }
    write.update(const LineupWriteState());
    return true;
  }
}

final songSearchProvider = FutureProvider.autoDispose
    .family<List<LineupSong>, ({int concertId, String keyword})>(
      (ref, key) {
        final query = key.keyword.trim();
        if (query.isEmpty) return const <LineupSong>[];
        return ref
            .watch(lineupRepositoryProvider)
            .searchSongs(key.concertId, query);
      },
      dependencies: [lineupRepositoryProvider],
      retry: (_, _) => null,
    );

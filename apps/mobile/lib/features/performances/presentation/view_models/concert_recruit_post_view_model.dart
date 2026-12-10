import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../recruitments/models/recruit_post_failure.dart';
import '../providers/concert_detail_providers.dart';
import '../providers/concert_recruit_post_providers.dart';

/// 공연 페이지에서 공고에 하는 명령.
enum ConcertRecruitPostCommand { close, delete }

/// 공고 마감·삭제 상태.
class ConcertRecruitPostState {
  const ConcertRecruitPostState({this.running, this.done, this.failure});

  /// 보내는 중인 명령. 있으면 다른 명령을 받지 않는다.
  final ConcertRecruitPostCommand? running;

  /// 마지막으로 끝난 명령. 화면은 이 값이 생기면 안내를 띄운다.
  final ConcertRecruitPostCommand? done;

  /// 마지막 실패 이유. 화면은 이 값이 생기면 안내를 띄운다.
  final RecruitPostFailureReason? failure;
}

/// 공연 ID별 공고 마감·삭제 (기능명세서 13). 주최 대표자만 버튼을 보지만 최종 판단은 서버가 한다.
final concertRecruitPostProvider = NotifierProvider.autoDispose
    .family<ConcertRecruitPostViewModel, ConcertRecruitPostState, int>(
      ConcertRecruitPostViewModel.new,
      dependencies: [
        concertRecruitPostRepositoryProvider,
        concertDetailProvider,
      ],
    );

class ConcertRecruitPostViewModel extends Notifier<ConcertRecruitPostState> {
  ConcertRecruitPostViewModel(this.concertId);

  final int concertId;

  @override
  ConcertRecruitPostState build() => const ConcertRecruitPostState();

  /// 모집을 마감한다. 다시 열 수 없다.
  Future<void> close(int recruitPostId) =>
      _run(ConcertRecruitPostCommand.close, recruitPostId);

  /// 공고를 지운다. 공연에는 새 공고를 쓸 수 있다.
  Future<void> delete(int recruitPostId) =>
      _run(ConcertRecruitPostCommand.delete, recruitPostId);

  /// 안내를 닫았다. 같은 결과로 안내를 다시 띄우지 않는다.
  void acknowledge() {
    if (state.running != null) return;
    state = const ConcertRecruitPostState();
  }

  /// 같은 명령을 다시 보내도 서버가 `RECRUIT_004`·`RECRUIT_001`로 끝내 두 번 반영되지 않는다.
  Future<void> _run(
    ConcertRecruitPostCommand command,
    int recruitPostId,
  ) async {
    if (state.running != null) return;
    state = ConcertRecruitPostState(running: command);
    final operation = ref;
    final repository = operation.read(concertRecruitPostRepositoryProvider);
    try {
      switch (command) {
        case ConcertRecruitPostCommand.close:
          await repository.close(recruitPostId);
        case ConcertRecruitPostCommand.delete:
          await repository.delete(recruitPostId);
      }
      if (!operation.mounted) return;
      state = ConcertRecruitPostState(done: command);
      // 쓰기를 한 쪽이 갱신 책임을 진다. 모집 현황 카드가 새 상태로 바뀐다.
      operation.invalidate(concertDetailProvider(concertId));
    } catch (error) {
      if (!operation.mounted) return;
      if (kDebugMode) {
        debugPrint('[ConcertRecruitPost] ${command.name} 실패: $error');
      }
      final reason = switch (error) {
        RecruitPostFailure(:final reason) => reason,
        _ => RecruitPostFailureReason.failed,
      };
      state = ConcertRecruitPostState(failure: reason);
      // 이미 지워졌거나 마감된 공고면 화면의 모집 현황이 오래된 것이다.
      if (reason == RecruitPostFailureReason.postMissing ||
          reason == RecruitPostFailureReason.postClosed) {
        operation.invalidate(concertDetailProvider(concertId));
      }
    }
  }
}

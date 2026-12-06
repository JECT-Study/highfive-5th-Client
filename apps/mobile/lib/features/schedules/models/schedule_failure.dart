/// 일정을 읽거나 바꾸지 못한 이유. 안내 문구는 화면이 정한다.
enum ScheduleFailureReason {
  /// 일정이 없다 (이미 삭제됐다).
  missing,

  /// 등록한 본인이 아니다. 수정·삭제는 본인만 한다.
  forbidden,

  /// 그 밖의 실패. 다시 시도할 수 있다.
  failed,
}

class ScheduleFailure implements Exception {
  const ScheduleFailure(this.reason);

  final ScheduleFailureReason reason;

  @override
  String toString() => 'ScheduleFailure($reason)';
}

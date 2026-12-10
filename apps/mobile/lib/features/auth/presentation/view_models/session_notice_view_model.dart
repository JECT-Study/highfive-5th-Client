import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/session_notice.dart';

/// 서버가 세션을 끝낸 이유를 로그인 화면까지 전한다 (앱 공통, keepAlive).
/// 세션·로그인 ViewModel이 채우고, 로그인 화면이 사용자가 안내를 닫을 때 비운다.
final sessionNoticeProvider =
    NotifierProvider<SessionNoticeViewModel, SessionNotice?>(
      SessionNoticeViewModel.new,
    );

class SessionNoticeViewModel extends Notifier<SessionNotice?> {
  @override
  SessionNotice? build() => null;

  void show(SessionNotice notice) => state = notice;

  void dismiss() => state = null;
}

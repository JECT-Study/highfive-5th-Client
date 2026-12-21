/// 사용 분석. 보내기가 실패해도 화면 동작을 막지 않는다.
///
/// 사용자가 허용하기 전에는 아무것도 보내지 않는다 (선택 동의, 기본 꺼짐).
/// 이벤트 속성에는 서버 ID·경로 패턴·enum 이름만 넣는다.
/// 토큰·이메일·닉네임·입력한 글 같은 개인정보는 넣지 않는다 (AGENTS.md 6번).
abstract interface class Analytics {
  /// 이 빌드에서 분석을 쓸 수 있는지. false면 설정의 허용 토글을 숨긴다 (dev·테스트).
  bool get available;

  /// 사용자가 허용했는지.
  Future<bool> isEnabled();

  /// 동의 팝업이나 설정 토글의 답. 끄면 이후 이벤트·녹화를 멈춘다.
  /// 이미 보낸 데이터는 지우지 않는다. 답했으니 다시 묻지 않는다.
  Future<void> setEnabled(bool enabled);

  /// 로그인한 사용자에게 동의 팝업을 띄워야 하는지 (아직 답하지 않음).
  Future<bool> shouldAskConsent();

  void track(String event, [Map<String, Object> properties = const {}]);

  /// 로그인한 사용자를 서버 사용자 ID로 식별한다.
  void identify(String userId);

  /// 로그아웃했다. 새 익명 ID로 바꾸고 허용과 답한 기록을 지운다.
  /// 동의는 계정마다 받으므로 다음에 로그인한 계정에게 다시 묻는다.
  void reset();
}

/// 아무것도 보내지 않고 묻지도 않는다. 테스트와 토큰 없이 띄운 앱(dev)이 쓴다.
class NoopAnalytics implements Analytics {
  const NoopAnalytics();

  @override
  bool get available => false;

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<void> setEnabled(bool enabled) async {}

  @override
  Future<bool> shouldAskConsent() async => false;

  @override
  void track(String event, [Map<String, Object> properties = const {}]) {}

  @override
  void identify(String userId) {}

  @override
  void reset() {}
}

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/analytics_session_binding.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/core/analytics/analytics.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/presentation/view_models/session_view_model.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _RecordingAnalytics implements Analytics {
  _RecordingAnalytics({this.askConsent = false});

  /// 아직 동의 팝업에 답하지 않았는지.
  bool askConsent;
  final calls = <String>[];
  final screens = <Map<String, Object>>[];

  @override
  bool get available => true;

  @override
  Future<bool> isEnabled() async => false;

  @override
  Future<void> setEnabled(bool enabled) async {
    askConsent = false;
    calls.add('enabled:$enabled');
  }

  @override
  Future<bool> shouldAskConsent() async => askConsent;

  @override
  void track(String event, [Map<String, Object> properties = const {}]) {
    calls.add(event);
    if (event == 'screen_viewed') screens.add(properties);
  }

  @override
  void identify(String userId) => calls.add('identify:$userId');

  @override
  void reset() => calls.add('reset');
}

/// 저장소 없이 테스트가 세션을 바꾼다.
class _FakeSession extends SessionViewModel {
  _FakeSession(this._initial);

  final Session? _initial;

  @override
  Future<Session?> build() async => _initial;

  void set(AsyncValue<Session?> value) => state = value;
}

/// 서버 액세스 토큰 모양(`sub`가 사용자 ID)의 세션.
Session _sessionOf(int userId) {
  final claims = base64Url.encode(
    utf8.encode(jsonEncode({'type': 'ACCESS', 'sub': '$userId'})),
  );
  return Session(accessToken: 'header.$claims.signature');
}

Future<({_RecordingAnalytics analytics, _FakeSession session, GoRouter router})>
_open(
  WidgetTester tester, {
  Session? signedIn,
  _RecordingAnalytics? analytics,
}) async {
  final recording = analytics ?? _RecordingAnalytics();
  final session = _FakeSession(signedIn);
  final router = GoRouter(
    initialLocation: '/recruit',
    routes: [
      GoRoute(
        path: '/recruit',
        builder: (_, _) => const SizedBox(),
        routes: [GoRoute(path: ':postId', builder: (_, _) => const SizedBox())],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        analyticsProvider.overrideWithValue(recording),
        sessionProvider.overrideWith(() => session),
        routerProvider.overrideWithValue(router),
      ],
      child: MaterialApp.router(
        theme: AppTheme.appDefault,
        routerConfig: router,
        builder: (_, child) => AnalyticsSessionBinding(child: child!),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return (analytics: recording, session: session, router: router);
}

void main() {
  testWidgets('로그인 상태로 열면 서버 사용자 ID로 식별한다', (tester) async {
    final app = await _open(tester, signedIn: _sessionOf(7));

    expect(app.analytics.calls, contains('identify:7'));
    expect(app.analytics.calls, isNot(contains('reset')));
  });

  testWidgets('로그아웃하면 저장 중(로딩)은 건너뛰고 끝난 뒤 한 번만 초기화한다', (tester) async {
    final app = await _open(tester, signedIn: _sessionOf(7));
    app.analytics.calls.clear();

    app.session.set(const AsyncLoading());
    await tester.pump();
    expect(app.analytics.calls, isEmpty);

    app.session.set(const AsyncData(null));
    await tester.pump();
    expect(app.analytics.calls, ['reset']);
  });

  testWidgets('다른 계정으로 바뀌면 초기화한 뒤 새 계정으로 식별한다', (tester) async {
    final app = await _open(tester, signedIn: _sessionOf(7));
    app.analytics.calls.clear();

    app.session.set(AsyncData(_sessionOf(8)));
    await tester.pump();

    expect(app.analytics.calls, ['reset', 'identify:8']);
  });

  testWidgets('화면 이동은 실제 ID 없이 경로 패턴만 남기고 같은 화면은 다시 보내지 않는다', (tester) async {
    final app = await _open(tester);

    app.router.go('/recruit/42');
    await tester.pumpAndSettle();
    app.router.go('/recruit/43');
    await tester.pumpAndSettle();

    expect(app.analytics.screens, [
      {'path': '/recruit'},
      {'path': '/recruit/:postId'},
    ]);
  });

  testWidgets('아직 답하지 않은 로그인 사용자에게 한 번 묻고, 동의하면 허용한다', (tester) async {
    final app = await _open(
      tester,
      signedIn: _sessionOf(7),
      analytics: _RecordingAnalytics(askConsent: true),
    );
    expect(find.byType(Dialog), findsOneWidget);

    await tester.tap(find.text('동의'));
    await tester.pumpAndSettle();

    expect(find.byType(Dialog), findsNothing);
    expect(app.analytics.calls, contains('enabled:true'));

    app.router.go('/recruit/42');
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('동의하지 않으면 허용하지 않은 채 답한 것으로 남긴다', (tester) async {
    final app = await _open(
      tester,
      signedIn: _sessionOf(7),
      analytics: _RecordingAnalytics(askConsent: true),
    );

    await tester.tap(find.text('동의 안 함'));
    await tester.pumpAndSettle();

    expect(app.analytics.calls, contains('enabled:false'));
    expect(app.analytics.calls, isNot(contains('enabled:true')));
  });

  testWidgets('이미 답했거나 로그인 전이면 묻지 않는다', (tester) async {
    await _open(tester, signedIn: _sessionOf(7));
    expect(find.byType(Dialog), findsNothing);

    await _open(tester, analytics: _RecordingAnalytics(askConsent: true));
    expect(find.byType(Dialog), findsNothing);
  });
}

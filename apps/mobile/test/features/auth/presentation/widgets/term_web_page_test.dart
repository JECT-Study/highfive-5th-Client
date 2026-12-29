import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/auth/data/repositories/terms_repository.dart';
import 'package:highfive/features/auth/data/services/terms_service.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/term.dart';
import 'package:highfive/features/auth/presentation/providers/terms_providers.dart';
import 'package:highfive/features/auth/presentation/view_models/terms_view_model.dart';
import 'package:highfive/features/auth/presentation/views/term_document_view.dart';
import 'package:highfive/features/auth/presentation/views/terms_agreement_sheet.dart';
import 'package:highfive/features/auth/presentation/views/terms_detail_view.dart';
import 'package:highfive/features/auth/presentation/widgets/term_web_page.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:highfive/shared/widgets/loading_view.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'terms_webview_fixture.dart';

const _plain = 'https://example.test/terms/1';
final _service = service.contentUrl!;
final _privacy = privacy.contentUrl!;
final _serviceOrigin = Uri.parse(_service).origin;

final _view = find.byType(WebViewWidget);
final _failure = find.byType(ErrorView);
final _loading = find.byType(LoadingView);
final _buttons = find.byType(AppButton);

Future<void> _open(WidgetTester tester, String url) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: TermWebPage(title: '약관', url: url),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// 오류 화면의 위쪽(다시 시도)·아래쪽(브라우저로 열기) 버튼.
Future<void> _retry(WidgetTester tester) async {
  await tester.tap(_buttons.first);
  await tester.pump();
  await tester.pump();
}

Future<void> _openBrowser(WidgetTester tester) async {
  await tester.tap(_buttons.last);
  await tester.pump();
}

/// 동의 저장이 불렸는지만 기록한다.
class _Repository extends TermsRepository {
  _Repository() : super(TermsService(Dio()));
  int saves = 0;

  @override
  Future<List<Term>> fetchTerms() async => const [service, privacy];

  @override
  Future<NextStep> saveAgreements(List<Term> terms, Set<int> agreedIds) async {
    saves++;
    return NextStep.profile;
  }
}

void main() {
  late TermsPlatform platform;

  void install(WidgetTester tester) =>
      platform = TermsPlatform()..install(tester);

  group('여는 주소', () {
    for (final url in [_service, _privacy]) {
      testWidgets('약관 노션 문서는 이동 제한을 건 뒤 스크립트를 켜고 연다: $url', (tester) async {
        install(tester);
        await _open(tester, url);

        expect(platform.last.loads, [url]);
        expect(platform.last.modeAtLoad, JavaScriptMode.unrestricted);
        expect(platform.last.guardedAtLoad, isTrue);
      });
    }

    testWidgets('다른 https 문서는 스크립트를 끄고 열고 같은 사이트 안에서만 이동한다', (tester) async {
      install(tester);
      await _open(tester, _plain);
      final delegate = platform.last.delegate;

      expect(platform.last.loads, [_plain]);
      expect(platform.last.modeAtLoad, JavaScriptMode.disabled);
      expect(
        await delegate.request('https://example.test/terms/1/'),
        NavigationDecision.navigate,
      );
      delegate.finish!('https://example.test/terms/1/');
      await tester.pump();
      expect(_loading, findsNothing);
      for (final url in [
        'http://example.test/terms/1',
        'https://evil.test/terms/1',
        _service,
      ]) {
        expect(await delegate.request(url), NavigationDecision.prevent);
      }
      await tester.pump();
      expect(_view, findsOneWidget);
    });

    for (final url in [
      '',
      'terms/1',
      'http://same-drill-1b1.notion.site/42d163d756708071bbbef90d1a10cf39',
      'javascript:alert(1)',
      'data:text/html,hi',
      'file:///etc/hosts',
      'intent://terms#Intent;end',
      'https://',
      'https://%zz',
      'https://user:pw@example.test/terms',
      'https://same-drill-1b1.notion.site@evil.test/terms',
      'https://example.test:8443/terms',
    ]) {
      testWidgets('안전하지 않은 주소는 앱에서도 브라우저로도 열지 않는다: "$url"', (tester) async {
        install(tester);
        await _open(tester, url);

        expect(tester.takeException(), isNull);
        expect(platform.controllers, isEmpty);
        expect(_loading, findsNothing);
        expect(_buttons, findsNothing);
        expect(find.byType(AppIconButton), findsOneWidget);
      });
    }

    for (final url in [
      '$_serviceOrigin/4318eb158ab880499cb6d9971d3cd412',
      '$_serviceOrigin/other-42d163d756708071bbbef90d1a10cf39',
      '$_service/child',
      '$_service?p=4318eb158ab880499cb6d9971d3cd412',
      'https://evil.notion.site/42d163d756708071bbbef90d1a10cf39',
      'https://www.notion.so/42d163d756708071bbbef90d1a10cf39',
    ]) {
      testWidgets('등록되지 않은 노션 문서는 스크립트를 켜지 않고 브라우저만 권한다: $url', (tester) async {
        install(tester);
        platform.launch = () async => true;
        await _open(tester, url);

        expect(platform.controllers, isEmpty);
        expect(platform.launches, isEmpty);
        await _openBrowser(tester);
        await tester.pump();
        expect(platform.launches, [url]);
      });
    }
  });

  group('문서 밖 이동', () {
    final outside = [
      _service.replaceFirst('https', 'http'),
      _privacy,
      '$_serviceOrigin/',
      '$_serviceOrigin/4318eb158ab880499cb6d9971d3cd412',
      '$_service/child',
      '$_service?p=4318eb158ab880499cb6d9971d3cd412',
      '$_serviceOrigin:8443/42d163d756708071bbbef90d1a10cf39',
      'https://user@same-drill-1b1.notion.site/42d163d756708071bbbef90d1a10cf39',
      'https://same-drill-1b1.notion.site.evil.test/42d163d756708071bbbef90d1a10cf39',
      'https://www.notion.so/login',
      'about:blank',
      'javascript:alert(1)',
      'intent://scan#Intent;end',
      'tel:01000000000',
      '%zz',
      '',
    ];

    testWidgets('본문이 열린 뒤의 다른 이동은 막고 보던 문서를 그대로 둔다', (tester) async {
      install(tester);
      await _open(tester, _service);
      final delegate = platform.last.delegate..finish!(_service);
      await tester.pump();

      for (final url in outside) {
        expect(
          await delegate.request(url),
          NavigationDecision.prevent,
          reason: url,
        );
      }
      expect(
        await delegate.request('$_service#main'),
        NavigationDecision.navigate,
      );
      await tester.pump();

      expect(_view, findsOneWidget);
      expect(_failure, findsNothing);
      expect(platform.launches, isEmpty);
    });

    testWidgets('여는 도중 다른 곳으로 넘기면 막고 바로 오류를 보인다', (tester) async {
      for (final url in outside) {
        install(tester);
        await tester.pumpWidget(const SizedBox.shrink());
        await _open(tester, _service);

        expect(
          await platform.last.delegate.request(url),
          NavigationDecision.prevent,
          reason: url,
        );
        await tester.pump();

        expect(_failure, findsOneWidget, reason: url);
        expect(_view, findsNothing, reason: url);
        expect(platform.launches, isEmpty);
      }
    });

    testWidgets('하위 프레임은 웹 주소만 연다', (tester) async {
      install(tester);
      await _open(tester, _service);
      final delegate = platform.last.delegate;

      for (final url in [
        'https://aif.notion.com/aif-production.html',
        'about:blank',
      ]) {
        expect(
          await delegate.request(url, main: false),
          NavigationDecision.navigate,
        );
      }
      for (final url in ['tel:010', 'intent://x', 'http://a.test', 'app://x']) {
        expect(
          await delegate.request(url, main: false),
          NavigationDecision.prevent,
        );
      }
      await tester.pump();
      expect(_failure, findsNothing);
    });

    for (final signal in ['start', 'change']) {
      testWidgets('막지 못한 이동($signal)이 보이면 웹뷰를 내리고 비운다', (tester) async {
        install(tester);
        await _open(tester, _service);
        final controller = platform.last;
        controller.delegate.finish!(_service);
        await tester.pump();

        signal == 'start'
            ? controller.delegate.start!(_privacy)
            : controller.delegate.change!(
                const UrlChange(url: 'https://evil.test/'),
              );
        await tester.pump();

        expect(_view, findsNothing);
        expect(_failure, findsOneWidget);
        expect(controller.loads.last, 'about:blank');
        expect(
          await controller.delegate.request('about:blank'),
          NavigationDecision.navigate,
        );
        expect(
          await controller.delegate.request(_service),
          NavigationDecision.prevent,
        );
      });
    }
  });

  group('본문 실패', () {
    final failures = <String, void Function(ProbeDelegate)>{
      '연결 실패': (d) => d.fail(_service),
      '주소 없는 연결 실패(iOS)': (d) => d.fail(null),
      '본문 HTTP 오류(Android)': (d) => d.status(_service),
      '본문 HTTP 오류(iOS)': (d) => d.status(null),
      '인증서 오류': (d) => expect(d.certificate(), isTrue),
    };
    for (final MapEntry(key: name, value: fail) in failures.entries) {
      testWidgets('$name면 오류를 보이고 늦은 완료 신호는 무시하며 다시 시도로 새로 연다', (tester) async {
        install(tester);
        await _open(tester, _service);
        final first = platform.last;

        fail(first.delegate);
        first.delegate.finish?.call(_service);
        await tester.pump();

        expect(_failure, findsOneWidget);
        expect(_loading, findsNothing);
        expect(_view, findsNothing);
        expect(platform.launches, isEmpty);

        await _retry(tester);
        expect(platform.controllers, hasLength(2));
        expect(platform.last.loads, [_service]);
        expect(platform.last.modeAtLoad, JavaScriptMode.unrestricted);
        expect(platform.last.guardedAtLoad, isTrue);
        expect(_loading, findsOneWidget);

        // 앞선 시도의 늦은 신호는 새 시도를 끝내지도 실패시키지도 않는다.
        first.delegate.finish?.call(_service);
        first.delegate.fail(_service);
        await tester.pump();
        expect(_loading, findsOneWidget);
        expect(_failure, findsNothing);

        platform.last.delegate.finish!(_service);
        await tester.pump();
        expect(_loading, findsNothing);
        expect(_view, findsOneWidget);
      });
    }

    final broken = <String, void Function(TermsPlatform)>{
      '웹뷰 없음': (p) => p.unsupported = true,
      '웹뷰 표시 불가': (p) => p.rejectView = true,
      '이동 제한 설정 실패': (p) => p.rejectDelegate = true,
      '열기 요청 실패': (p) => p.rejectLoad = true,
    };
    for (final MapEntry(key: name, value: breakIt) in broken.entries) {
      testWidgets('$name이면 예외 대신 오류를 보인다', (tester) async {
        install(tester);
        breakIt(platform);
        await _open(tester, _service);

        expect(tester.takeException(), isNull);
        expect(_failure, findsOneWidget);
        if (platform.rejectDelegate) expect(platform.last.loads, isEmpty);
      });
    }

    testWidgets('응답도 준비도 끝나지 않으면 시간 제한 뒤 오류를 보인다', (tester) async {
      for (final held in [false, true]) {
        install(tester);
        if (held) platform.holdMode = Completer<void>().future;
        await tester.pumpWidget(const SizedBox.shrink());
        await _open(tester, _service);
        expect(_loading, findsOneWidget);

        await tester.pump(const Duration(minutes: 1));

        expect(_loading, findsNothing);
        expect(_failure, findsOneWidget);
      }
    });

    testWidgets('본문이 열리면 시간 제한이 지나도 그대로다', (tester) async {
      install(tester);
      await _open(tester, _service);
      platform.last.delegate.finish!(_service);
      await tester.pump(const Duration(minutes: 1));

      expect(_view, findsOneWidget);
      expect(_failure, findsNothing);
    });

    testWidgets('하위 리소스·프레임 오류와 취소는 본문을 바꾸지 않는다', (tester) async {
      install(tester);
      await _open(tester, _service);
      final delegate = platform.last.delegate;
      await delegate.request('https://aif.notion.com/a.html', main: false);

      void noise() {
        delegate.fail('https://cdn.test/a.png', main: false);
        delegate.fail('https://cdn.test/a.png', main: null);
        delegate.status('$_serviceOrigin/api/v3/ping');
        delegate.status(null); // iOS: 하위 프레임 응답도 주소 없이 온다.
        delegate.error!(
          const WebResourceError(
            errorCode: -999, // iOS NSURLErrorCancelled
            description: 'cancelled',
            isForMainFrame: true,
          ),
        );
      }

      noise();
      await tester.pump();
      expect(_failure, findsNothing);
      expect(_loading, findsOneWidget);

      delegate.finish!(_service);
      noise();
      delegate.fail('https://evil.test/blocked');
      expect(delegate.certificate(), isTrue);
      await tester.pump();
      expect(_failure, findsNothing);
      expect(_loading, findsNothing);
      expect(_view, findsOneWidget);
    });

    testWidgets('본문을 보던 중 웹 프로세스가 죽으면 빈 화면 대신 오류를 보인다', (tester) async {
      install(tester);
      await _open(tester, _service);
      platform.last.delegate.finish!(_service);
      await tester.pump();
      platform.last.delegate.error!(
        const WebResourceError(
          errorCode: 2,
          description: 'terminated',
          errorType: WebResourceErrorType.webContentProcessTerminated,
          isForMainFrame: true,
        ),
      );
      await tester.pump();

      expect(_failure, findsOneWidget);
    });
  });

  group('겹친 요청', () {
    testWidgets('문서가 바뀌면 이전 문서의 신호는 새 문서에 닿지 않는다', (tester) async {
      install(tester);
      await _open(tester, _service);
      final old = platform.last;
      await _open(tester, _privacy);

      expect(platform.last.loads, [_privacy]);
      old.delegate.finish!(_service);
      platform.last.delegate.finish!(_service);
      await tester.pump();
      expect(_loading, findsOneWidget);

      old.delegate.fail(_service);
      old.delegate.start?.call('https://evil.test/');
      await tester.pump();
      expect(_failure, findsNothing);

      platform.last.delegate.finish!(_privacy);
      await tester.pump();
      expect(_loading, findsNothing);
      expect(_view, findsOneWidget);
    });

    for (final closed in [true, false]) {
      testWidgets('준비 중에 ${closed ? '화면을 닫으면' : '문서가 바뀌면'} 이전 문서를 열지 않는다', (
        tester,
      ) async {
        install(tester);
        final mode = Completer<void>();
        platform.holdMode = mode.future;
        await _open(tester, _service);
        final old = platform.last;
        closed
            ? await tester.pumpWidget(const SizedBox.shrink())
            : await _open(tester, _privacy);
        mode.complete();
        await tester.pump();
        await tester.pump();

        expect(old.loads, isEmpty);
        if (!closed) expect(platform.last.loads, [_privacy]);
        expect(tester.takeException(), isNull);
        await tester.pump(const Duration(minutes: 1));
      });
    }

    testWidgets('화면을 닫은 뒤 도착한 신호는 무시한다', (tester) async {
      install(tester);
      await _open(tester, _service);
      final delegate = platform.last.delegate;
      await tester.pumpWidget(const SizedBox.shrink());

      expect(() => delegate.finish!(_service), returnsNormally);
      expect(() => delegate.fail(_service), returnsNormally);
      expect(() => delegate.start!('https://evil.test/'), returnsNormally);
      expect(await delegate.request(_service), NavigationDecision.prevent);
      await tester.pump(const Duration(minutes: 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('브라우저로 열기', () {
    Future<void> failed(WidgetTester tester) async {
      install(tester);
      await _open(tester, _service);
      platform.last.delegate.fail(_service);
      await tester.pump();
    }

    testWidgets('눌렀을 때만 원래 주소를 한 번 열고 여는 동안 다시 눌러도 겹치지 않는다', (tester) async {
      await failed(tester);
      final opened = Completer<bool>();
      platform.launch = () => opened.future;
      expect(platform.launches, isEmpty);

      // 버튼이 로딩으로 바뀌기 전 같은 프레임의 두 번 누름과, 바뀐 뒤의 누름.
      await tester.tap(_buttons.last);
      await tester.tap(_buttons.last);
      await tester.pump();
      await _openBrowser(tester);
      expect(platform.launches, [_service]);

      opened.complete(true);
      await tester.pump();
      await tester.pump();
      expect(find.byType(TermWebPage), findsOneWidget);

      await _openBrowser(tester);
      expect(platform.launches, [_service, _service]);
    });

    final refusals = <String, Future<bool> Function()>{
      '거절': () async => false,
      '예외': () async => throw PlatformException(code: 'no_browser'),
      '무응답': () => Completer<bool>().future,
    };
    for (final MapEntry(key: name, value: launch) in refusals.entries) {
      testWidgets('브라우저가 열리지 않으면($name) 알리고 두 동작을 계속 쓸 수 있다', (tester) async {
        await failed(tester);
        platform.launch = launch;
        final before = tester.widget<ErrorView>(_failure).message;

        await _openBrowser(tester);
        await tester.pump(const Duration(minutes: 1));
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(tester.widget<ErrorView>(_failure).message, isNot(before));
        await _openBrowser(tester);
        expect(platform.launches, hasLength(2));
        await tester.pump(const Duration(minutes: 1));

        await _retry(tester);
        expect(platform.last.loads, [_service]);
        expect(_loading, findsOneWidget);
      });
    }

    testWidgets('다시 시도한 뒤 도착한 열기 실패는 새 시도의 안내를 바꾸지 않는다', (tester) async {
      await failed(tester);
      final message = tester.widget<ErrorView>(_failure).message;
      final opened = Completer<bool>();
      platform.launch = () => opened.future;
      await _openBrowser(tester);
      await _retry(tester);
      opened.complete(false);
      platform.last.delegate.fail(_service);
      await tester.pump();
      await tester.pump();

      expect(tester.widget<ErrorView>(_failure).message, message);
    });
  });

  group('실제 진입 화면', () {
    testWidgets('설정의 이용약관은 서버가 준 서비스 문서를 연다', (tester) async {
      install(tester);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [termsRepositoryProvider.overrideWithValue(_Repository())],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const TermDocumentView(
              code: TermDocumentView.serviceCode,
              title: '이용약관',
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(platform.last.loads, [_service]);
      expect(platform.last.modeAtLoad, JavaScriptMode.unrestricted);
    });

    testWidgets('온보딩에서 본문 실패를 겪고 돌아와도 고른 동의만 남고 저장하지 않는다', (tester) async {
      install(tester);
      final repository = _Repository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            termsRepositoryProvider.overrideWithValue(repository),
            termsViewModelProvider.overrideWithBuild(
              (_, _) async => const TermsState(terms: [service, privacy]),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TermsAgreementSheet(
                  onViewTerm: (term) => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TermsDetailView(termId: term.id),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(TermsAgreementSheet.termKey(service)));
      await tester.pump();
      final row = find.byKey(TermsAgreementSheet.termKey(privacy));
      await tester.tap(
        find.descendant(of: row, matching: find.byType(GestureDetector)).last,
      );
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(platform.last.loads, [_privacy]);
      expect(platform.last.modeAtLoad, JavaScriptMode.unrestricted);
      platform.last.delegate.fail(_privacy);
      await tester.pump();
      platform.launch = () async => true;
      final page = find.byType(TermWebPage);
      await tester.tap(
        find.descendant(of: page, matching: find.byType(AppButton)).last,
      );
      await tester.pumpAndSettle();
      expect(platform.launches, [_privacy]);
      await tester.tap(
        find.descendant(of: page, matching: find.byType(AppIconButton)),
      );
      await tester.pumpAndSettle();

      final container = ProviderScope.containerOf(tester.element(row));
      expect(container.read(termsViewModelProvider).requireValue.agreedIds, {
        service.id,
      });
      expect(repository.saves, 0);
    });
  });
}

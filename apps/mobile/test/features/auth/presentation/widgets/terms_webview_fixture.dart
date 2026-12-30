import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/auth/models/term.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

// 앱의 실제 WebViewController·NavigationDelegate 아래에서 네이티브 동작만 대체한다.
const service = Term(
  id: 101,
  code: 'SERVICE',
  title: '서비스 이용약관',
  required: true,
  contentUrl:
      'https://same-drill-1b1.notion.site/42d163d756708071bbbef90d1a10cf39',
);
const privacy = Term(
  id: 102,
  code: 'PRIVACY',
  title: '개인정보 처리방침',
  required: true,
  contentUrl: 'https://fierce-appendix-ef7.notion.site/4318eb158ab880499cb6d9971d3cd412',
);

class TermsPlatform extends WebViewPlatform {
  final controllers = <ProbeController>[];
  final launches = <String>[];
  Future<bool> Function() launch = () async => false;
  Future<void>? holdMode;
  bool unsupported = false;
  bool rejectLoad = false;
  bool rejectDelegate = false;
  bool rejectView = false;

  ProbeController get last => controllers.last;

  void install(WidgetTester tester) {
    WebViewPlatform.instance = this;
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      final args = call.arguments as Map;
      launches.add(args['url'] as String);
      expect(args['useWebView'], isFalse);
      expect(args['useSafariVC'], isFalse);
      return launch();
    });
    addTearDown(() {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      );
    });
  }

  @override
  ProbeController createPlatformWebViewController(
    PlatformWebViewControllerCreationParams params,
  ) {
    if (unsupported) throw UnsupportedError('no native view');
    final controller = ProbeController(params, this);
    controllers.add(controller);
    return controller;
  }

  @override
  ProbeDelegate createPlatformNavigationDelegate(
    PlatformNavigationDelegateCreationParams params,
  ) => ProbeDelegate(params);

  @override
  PlatformWebViewWidget createPlatformWebViewWidget(
    PlatformWebViewWidgetCreationParams params,
  ) {
    if (rejectView) throw UnimplementedError();
    return _NativeSlot(params);
  }
}

class _NativeSlot extends PlatformWebViewWidget {
  _NativeSlot(super.params) : super.implementation();

  @override
  Widget build(BuildContext context) => const SizedBox.expand(
    child: Align(
      alignment: Alignment.bottomCenter,
      child: Text('QA · WebView 대역 (본문 미렌더링)', textAlign: TextAlign.center),
    ),
  );
}

class ProbeController extends PlatformWebViewController {
  ProbeController(super.params, this.owner) : super.implementation();
  final TermsPlatform owner;
  late ProbeDelegate delegate;
  JavaScriptMode? mode;
  final loads = <String>[];
  JavaScriptMode? modeAtLoad;
  bool guardedAtLoad = false;

  @override
  Future<void> setJavaScriptMode(JavaScriptMode value) async {
    await owner.holdMode;
    mode = value;
  }

  @override
  Future<void> setPlatformNavigationDelegate(
    covariant ProbeDelegate handler,
  ) async {
    if (owner.rejectDelegate) throw PlatformException(code: 'no_delegate');
    delegate = handler;
  }

  @override
  Future<void> loadRequest(LoadRequestParams params) async {
    loads.add(params.uri.toString());
    modeAtLoad = mode;
    guardedAtLoad = delegate.navigate != null;
    if (owner.rejectLoad) throw PlatformException(code: 'load_failed');
  }
}

class _CertificateFailure extends PlatformSslAuthError {
  _CertificateFailure() : super(certificate: null, description: 'expired');
  bool cancelled = false;
  bool proceeded = false;

  @override
  Future<void> cancel() async => cancelled = true;

  @override
  Future<void> proceed() async => proceeded = true;
}

class ProbeDelegate extends PlatformNavigationDelegate {
  ProbeDelegate(super.params) : super.implementation();
  NavigationRequestCallback? navigate;
  PageEventCallback? start;
  PageEventCallback? finish;
  UrlChangeCallback? change;
  WebResourceErrorCallback? error;
  HttpResponseErrorCallback? http;
  SslAuthErrorCallback? ssl;

  Future<NavigationDecision?> request(String url, {bool main = true}) async =>
      navigate?.call(NavigationRequest(url: url, isMainFrame: main));

  void fail(String? url, {bool? main = true}) => error?.call(
    WebResourceError(
      errorCode: -2,
      description: 'QA host lookup failure',
      errorType: WebResourceErrorType.hostLookup,
      url: url,
      isForMainFrame: main,
    ),
  );

  void status(String? url) => http?.call(
    HttpResponseError(
      request: url == null ? null : WebResourceRequest(uri: Uri.parse(url)),
      response: const WebResourceResponse(uri: null, statusCode: 503),
    ),
  );

  /// 인증서 오류. 앱이 연결을 끊었으면(cancel) true.
  bool certificate() {
    final failure = _CertificateFailure();
    ssl?.call(failure);
    return failure.cancelled && !failure.proceeded;
  }

  @override
  Future<void> setOnSSlAuthError(SslAuthErrorCallback callback) async {
    ssl = callback;
  }

  @override
  Future<void> setOnNavigationRequest(
    NavigationRequestCallback callback,
  ) async {
    navigate = callback;
  }

  @override
  Future<void> setOnPageStarted(PageEventCallback callback) async {
    start = callback;
  }

  @override
  Future<void> setOnPageFinished(PageEventCallback callback) async {
    finish = callback;
  }

  @override
  Future<void> setOnUrlChange(UrlChangeCallback callback) async {
    change = callback;
  }

  @override
  Future<void> setOnWebResourceError(WebResourceErrorCallback callback) async {
    error = callback;
  }

  @override
  Future<void> setOnHttpError(HttpResponseErrorCallback callback) async {
    http = callback;
  }
}

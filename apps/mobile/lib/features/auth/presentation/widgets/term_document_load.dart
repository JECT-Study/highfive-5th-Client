import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../models/term_document.dart';

enum TermLoadStatus { loading, ready, failed }

/// 약관 본문을 한 번 여는 시도. 시도마다 WebView를 새로 만들고,
/// 끝난 시도(실패·취소)에 늦게 온 신호는 모두 버린다.
class TermDocumentLoad {
  TermDocumentLoad(this.document, {required this.onChanged}) {
    if (document.mode == TermDocumentMode.browserOnly) {
      _status = TermLoadStatus.failed;
      return;
    }
    // WebView 준비가 멈춰도 로딩이 끝나도록 시작할 때부터 잰다.
    _deadline = Timer(_timeout, _fail);
    unawaited(_open());
  }

  static const _timeout = Duration(seconds: 30);
  static const _blank = 'about:blank';
  static const _frameSchemes = {'https', 'about', 'blob', 'data'};

  /// iOS가 새 이동이나 앱이 막은 이동을 알리는 코드 (`NSURLErrorCancelled`). 실패가 아니다.
  static const _cancelledCode = -999;

  final TermDocument document;
  final VoidCallback onChanged;

  TermLoadStatus get status => _status;
  TermLoadStatus _status = TermLoadStatus.loading;

  /// 준비되는 대로 화면에 붙인다. 실패하면 null.
  Widget? get view => _view;
  Widget? _view;

  WebViewController? _controller;
  Timer? _deadline;
  bool _cancelled = false;

  /// 화면에 열려 있는 문서 주소. HTTP 오류가 본문 것인지 가릴 때 쓴다.
  late Uri _page = document.uri.removeFragment();

  /// 본문 응답을 받은 뒤에야 하위 프레임 요청이 나온다.
  bool _frameRequested = false;

  bool get _active => !_cancelled && _status != TermLoadStatus.failed;

  Future<void> _open() async {
    try {
      final controller = _controller = WebViewController();
      final view = WebViewWidget(controller: controller);
      await controller.setJavaScriptMode(
        document.mode == TermDocumentMode.scripted
            ? JavaScriptMode.unrestricted
            : JavaScriptMode.disabled,
      );
      await controller.setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: _decide,
          onPageStarted: _onMoved,
          onPageFinished: _onFinished,
          onUrlChange: (change) => _onMoved(change.url),
          onWebResourceError: _onResourceError,
          onHttpError: _onHttpError,
          onSslAuthError: _onCertificateError,
        ),
      );
      if (!_active) return;
      _view = view;
      onChanged();
      await controller.loadRequest(document.uri);
    } catch (_) {
      // WebView가 없는 기기(UnimplementedError 등)도 같은 오류 화면으로 간다.
      _fail();
    }
  }

  /// 화면을 떠나거나 새 시도로 바뀔 때. 이후 신호는 화면을 바꾸지 않는다.
  void cancel() {
    if (_cancelled) return;
    _cancelled = true;
    _release();
  }

  void _fail() {
    if (!_active) return;
    _status = TermLoadStatus.failed;
    _release();
    onChanged();
  }

  /// 화면에서 내린 문서의 스크립트가 계속 돌지 않게 비운다.
  void _release() {
    _deadline?.cancel();
    if (_view == null) return;
    _view = null;
    _controller?.loadRequest(Uri.parse(_blank)).ignore();
  }

  NavigationDecision _decide(NavigationRequest request) {
    if (!_active) {
      return request.url == _blank
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    if (!request.isMainFrame) {
      _frameRequested = true;
      final scheme = Uri.tryParse(request.url)?.scheme;
      return _frameSchemes.contains(scheme)
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    }
    if (document.allows(request.url)) {
      _onMoved(request.url);
      return NavigationDecision.navigate;
    }
    // 여는 도중이면 본문이 올 수 없다. 이미 열렸으면 보던 문서를 그대로 둔다.
    if (_status == TermLoadStatus.loading) _fail();
    return NavigationDecision.prevent;
  }

  /// 이동 요청 없이 주소가 바뀐 경우(폼 전송, 스크립트의 주소 변경)까지 확인한다.
  void _onMoved(String? url) {
    if (!_active || url == null || url.isEmpty || url == _blank) return;
    if (document.allows(url)) {
      _page = Uri.parse(url).removeFragment();
    } else {
      _fail();
    }
  }

  void _onFinished(String url) {
    if (!_active || !document.allows(url)) return;
    _deadline?.cancel();
    _status = TermLoadStatus.ready;
    onChanged();
  }

  void _onResourceError(WebResourceError error) {
    if (error.isForMainFrame != true || error.errorCode == _cancelledCode) {
      return;
    }
    // 열린 뒤 앱이 막은 다른 주소의 실패는 본문과 상관없다.
    final url = error.url;
    if (_status == TermLoadStatus.ready &&
        url != null &&
        !document.allows(url)) {
      return;
    }
    _fail();
  }

  void _onHttpError(HttpResponseError error) {
    final requested = error.request?.uri;
    // Android는 하위 리소스 오류도 주소와 함께, iOS는 하위 프레임 오류도 주소 없이 준다.
    final isDocument = requested == null
        ? _status == TermLoadStatus.loading && !_frameRequested
        : requested.removeFragment() == _page;
    if (isDocument) _fail();
  }

  /// 잘못된 인증서로는 절대 이어 가지 않는다. 막힌 본문은 완료 신호만 올 수 있어 여기서 끝낸다.
  void _onCertificateError(SslAuthError error) {
    error.cancel().ignore();
    if (_status == TermLoadStatus.loading) _fail();
  }
}

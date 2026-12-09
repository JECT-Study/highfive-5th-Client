import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../dto/kakao_venue_page_dto.dart';

/// 한 검색 화면에서 카카오 WebView와 요청별 응답을 관리한다.
class KakaoVenueSearchService {
  KakaoVenueSearchService(this.javascriptAppKey);
  final String javascriptAppKey;
  final controller = ValueNotifier<WebViewController?>(null);

  static const _timeout = Duration(seconds: 12);
  final _pending = <int, Completer<Map<String, dynamic>?>>{};
  int _lastId = 0;
  bool _disposed = false;
  Future<WebViewController>? _initialization;
  Completer<bool>? _sdkReady;

  void _checkActive() {
    if (_disposed) throw const FormatException('닫힌 공연장 검색');
  }

  Future<WebViewController> _initialize() async {
    _checkActive();
    final ready = Completer<bool>();
    _sdkReady = ready;
    final view = WebViewController();
    controller.value = view;
    await view.setJavaScriptMode(JavaScriptMode.unrestricted);
    _checkActive();
    await view.setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) {
          final localDocument =
              request.url == kakaoVenueOrigin || request.url == 'about:blank';
          return localDocument
              ? NavigationDecision.navigate
              : NavigationDecision.prevent;
        },
      ),
    );
    _checkActive();
    await view.addJavaScriptChannel(
      'VenueResults',
      onMessageReceived: (event) {
        if (_disposed || view != controller.value) return;
        try {
          final message = jsonDecode(event.message);
          if (message is! Map<String, dynamic>) {
            throw const FormatException();
          }
          if (message['ready'] case final bool initialized) {
            if (!ready.isCompleted) ready.complete(initialized);
          } else if (message['id'] case final int id) {
            _pending.remove(id)?.complete(message);
          } else {
            throw const FormatException();
          }
        } on FormatException {
          if (!ready.isCompleted) ready.complete(false);
          _discardPending();
        }
      },
    );
    _checkActive();
    await view.loadHtmlString(
      kakaoVenueSearchDocument(javascriptAppKey),
      baseUrl: kakaoVenueOrigin,
    );
    if (!await ready.future.timeout(_timeout, onTimeout: () => false)) {
      throw const FormatException('카카오 장소 검색 SDK 로드 실패');
    }
    return view;
  }

  Future<KakaoVenuePageDto> search(String query, int page) async {
    final initialization = _initialization ??= _initialize();
    late final WebViewController view;
    try {
      view = await initialization;
    } catch (_) {
      // 다음 검색에서는 일시적으로 실패한 SDK를 다시 불러온다.
      if (identical(initialization, _initialization)) _initialization = null;
      rethrow;
    }
    _checkActive();

    final id = ++_lastId;
    final result = Completer<Map<String, dynamic>?>();
    _pending[id] = result;
    try {
      final args = jsonEncode([id, query, page]);
      await view.runJavaScript('window.searchPlaces(...$args)');
      final message = await result.future.timeout(_timeout);
      if (message == null) throw const FormatException('검색 응답 만료');
      return KakaoVenuePageDto(message);
    } finally {
      _pending.remove(id);
    }
  }

  void _discardPending() {
    for (final result in _pending.values) {
      result.complete(null);
    }
    _pending.clear();
  }

  void dispose() {
    _disposed = true;
    final ready = _sdkReady;
    if (ready != null && !ready.isCompleted) ready.complete(false);
    _discardPending();
    controller.dispose();
  }
}

/// 콘솔에 등록된 웹 도메인을 loadHtmlString의 baseUrl로 전달한다.
/// SDK가 도메인 프로토콜에 맞춰 만든 CDN 요청도 HTTPS로 올린다.
const kakaoVenueOrigin = 'http://localhost/';

String kakaoVenueSearchDocument(String javascriptAppKey) {
  final key = Uri.encodeQueryComponent(javascriptAppKey);
  return '''
<!doctype html>
<html lang="ko">
<head>
<meta charset="utf-8">
<meta http-equiv="Content-Security-Policy" content="upgrade-insecure-requests; default-src 'none'; script-src 'unsafe-inline' https://dapi.kakao.com https://t1.kakaocdn.net; connect-src https://dapi.kakao.com;">
<script>
function send(value) {
  VenueResults.postMessage(JSON.stringify(value));
}
function startPlaces() {
  kakao.maps.load(function () {
    const places = new kakao.maps.services.Places();
    window.searchPlaces = function (id, query, page) {
      places.keywordSearch(query, function (items, status, pagination) {
        send({
          id: id,
          status: status,
          items: items,
          totalCount: pagination ? Number(pagination.totalCount) : 0,
          hasNext: pagination ? pagination.hasNextPage : false
        });
      }, {page: page});
    };
    send({ready: true});
  });
}
</script>
<script src="https://dapi.kakao.com/v2/maps/sdk.js?appkey=$key&amp;libraries=services&amp;autoload=false"
        onload="startPlaces()" onerror="send({ready: false})"></script>
</head>
<body></body>
</html>''';
}

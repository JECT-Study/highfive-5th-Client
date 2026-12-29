/// 약관 문서를 앱에서 어떻게 보여 줄지.
enum TermDocumentMode {
  /// 등록된 노션 약관. 스크립트가 있어야 본문이 나온다.
  scripted,

  /// 그 밖의 https 문서. 스크립트를 끄고 보인다.
  plain,

  /// 등록되지 않은 노션 문서. 스크립트를 켤 수 없어 앱에서는 본문이 나오지 않는다.
  browserOnly,
}

/// 서버가 준 `contentUrl`에서 확인한 약관 문서. 앱과 브라우저 모두 [uri]만 연다.
class TermDocument {
  const TermDocument._(this.uri, this.mode);

  final Uri uri;
  final TermDocumentMode mode;

  /// 스크립트를 켜는 문서 전부 (docs/api/terms.md `contentUrl`).
  /// 노션 문서를 새로 만들면 여기에 추가해야 앱 안에서 열린다. 그 전에는 브라우저로 안내한다.
  static const _scripted = {
    'same-drill-1b1.notion.site': '/42d163d756708071bbbef90d1a10cf39',
    'fierce-appendix-ef7.notion.site': '/4318eb158ab880499cb6d9971d3cd412',
  };

  static const _notionHosts = ['notion.site', 'notion.so', 'notion.com'];
  static final _hostPattern = RegExp(r'^[a-z0-9-]+(\.[a-z0-9-]+)+$');

  /// 열어도 되는 주소가 아니면 null (https가 아님, 깨짐, 계정 정보·다른 포트 포함).
  static TermDocument? parse(String url) {
    final uri = _webUri(url);
    if (uri == null) return null;
    final notion = _notionHosts.any(
      (host) => uri.host == host || uri.host.endsWith('.$host'),
    );
    return TermDocument._(
      uri,
      _isScripted(uri)
          ? TermDocumentMode.scripted
          : notion
          ? TermDocumentMode.browserOnly
          : TermDocumentMode.plain,
    );
  }

  /// 본문 화면이 [url]로 옮겨 가도 되는지.
  /// 스크립트를 켠 문서는 같은 문서(`#` 이동)만, 나머지는 같은 사이트 안에서만 된다.
  bool allows(String url) {
    final target = _webUri(url);
    if (target == null || target.host != uri.host) return false;
    return mode != TermDocumentMode.scripted || _isScripted(target);
  }

  static bool _isScripted(Uri uri) =>
      _scripted[uri.host] == uri.path && !uri.hasQuery;

  static Uri? _webUri(String url) {
    final uri = Uri.tryParse(url);
    if (uri == null ||
        !uri.isScheme('https') ||
        uri.userInfo.isNotEmpty ||
        uri.port != 443 ||
        !_hostPattern.hasMatch(uri.host)) {
      return null;
    }
    return uri;
  }
}

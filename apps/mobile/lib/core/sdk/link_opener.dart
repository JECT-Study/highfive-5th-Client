import 'package:url_launcher/url_launcher.dart';

/// `url_launcher` 래퍼. 서버가 준 웹 주소(SNS·영상 링크)를 앱 밖(브라우저·해당 앱)에서 연다.
/// 테스트는 이 클래스를 바꿔 끼운다.
class LinkOpener {
  const LinkOpener();

  /// http·https 주소만 연다. 다른 scheme(`tel:`, `javascript:` …)이나 깨진 주소는 열지 않고 false.
  Future<bool> openWeb(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('http') || uri.isScheme('https'))) {
      return false;
    }
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

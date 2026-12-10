import 'dart:ui';

import 'package:share_plus/share_plus.dart';

/// `share_plus` 래퍼. 시스템 공유 시트(iOS 공유 시트, Android Sharesheet)에 글을 넘긴다.
/// 권한·네이티브 설정은 필요 없다. 테스트는 이 클래스를 바꿔 끼운다.
class ShareSheet {
  const ShareSheet();

  /// [origin]은 iPad에서 시트가 붙을 위치 (누른 버튼의 화면 좌표). 휴대폰은 무시한다.
  Future<void> shareText(String text, {Rect? origin}) => SharePlus.instance
      .share(ShareParams(text: text, sharePositionOrigin: origin));
}

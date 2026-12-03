import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 메일 앱을 [address] 받는 사람으로 연다. 메일 앱이 없어 열지 못하면 false.
Future<bool> openMailTo(String address) async {
  try {
    return await launchUrl(Uri(scheme: 'mailto', path: address));
  } on PlatformException {
    return false;
  }
}

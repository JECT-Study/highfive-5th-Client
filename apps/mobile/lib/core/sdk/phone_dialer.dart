import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

/// 전화 앱을 [number]가 입력된 상태로 연다. 전화를 걸 수 없는 기기(시뮬레이터 등)면 false.
Future<bool> openPhoneDialer(String number) async {
  final digits = number.replaceAll(RegExp(r'[^0-9+]'), '');
  try {
    return await launchUrl(Uri(scheme: 'tel', path: digits));
  } on PlatformException {
    return false;
  }
}

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

const supportEmailAddress = 'highfive.jjak@gmail.com';

/// 메일 앱을 [address] 받는 사람으로 연다. 메일 앱이 없어 열지 못하면 false.
Future<bool> openMailTo(String address, {String? subject, String? body}) async {
  // mailto에서는 '+'가 공백으로 해석되지 않는 메일 앱도 있다.
  final query = {'subject': ?subject, 'body': ?body}.entries
      .map((entry) => '${entry.key}=${Uri.encodeComponent(entry.value)}')
      .join('&');
  try {
    return await launchUrl(
      Uri(scheme: 'mailto', path: address, query: query.isEmpty ? null : query),
    );
  } on PlatformException {
    return false;
  }
}

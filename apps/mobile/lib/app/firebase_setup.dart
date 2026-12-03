import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'env.dart';

/// Firebase(푸시)를 시작한다. 실패해도 앱은 쓸 수 있어야 하므로 false만 돌려준다.
///
/// `setupDi` 전에 부르고, 결과로 푸시 구현을 고른다.
Future<bool> initializeFirebase(AppEnv env) async {
  final options = env.firebaseOptions(defaultTargetPlatform);
  if (options == null) return false;
  try {
    await Firebase.initializeApp(options: options);
    return true;
  } on Object catch (error) {
    // 설정값은 로그에 남기지 않는다.
    debugPrint('Firebase 시작 실패: ${error.runtimeType}');
    return false;
  }
}

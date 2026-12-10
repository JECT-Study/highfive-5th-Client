import 'dart:async';

import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';

/// 서버 설정 대역. 저장을 기록하고, [saveError]가 있으면 실패한다.
class FakeNotificationPreferencesRepository
    implements NotificationPreferencesRepository {
  FakeNotificationPreferencesRepository({
    this.stored = const NotificationPreferences(),
    this.asked = false,
  });

  NotificationPreferences stored;
  bool asked;
  final saved = <NotificationPreferences>[];

  Object? loadError;
  Object? saveError;

  /// 있으면 저장 응답을 테스트가 풀 때까지 붙잡는다.
  Completer<void>? saveGate;

  @override
  Future<NotificationPreferences> load() async {
    if (loadError case final error?) throw error;
    return stored;
  }

  @override
  Future<NotificationPreferences> save(
    NotificationPreferences preferences,
  ) async {
    saved.add(preferences);
    await saveGate?.future;
    if (saveError case final error?) throw error;
    return stored = preferences;
  }

  @override
  Future<bool> wasPermissionAsked() async => asked;

  @override
  Future<void> markPermissionAsked() async => asked = true;
}

import 'dart:async';

import '../../../../core/error/app_exception.dart';
import '../../../../core/network/session_expiry.dart';
import '../../models/app_notification.dart';
import '../../models/notification_failure.dart';
import '../services/notification_service.dart';

/// 알림 화면 목록·읽음·안 읽은 수의 계약. 실패는 [NotificationFailure]로 던진다.
abstract interface class NotificationRepository {
  /// 한 번에 받는 알림 수. ViewModel이 다음에 읽을 페이지를 셀 때도 쓴다.
  static const pageSize = 20;

  /// 받은 알림의 [page]번째 페이지(1부터), 최신순.
  Future<NotificationPage> fetchNotifications({required int page});

  /// 홈 종 점에 쓰는 안 읽은 알림 수.
  Future<int> fetchUnreadCount();

  Future<void> markRead(int id);

  /// 상단 "모두 읽음".
  Future<void> markAllRead();

  /// 읽음·모두 읽음이 서버에 반영되면 알린다. 홈 종 점이 다시 읽는다.
  /// 알림 화면이 응답 전에 닫혀도 알린다.
  Stream<void> get readChanges;
}

/// 실서버 `/api/v1/notifications`. 결과를 보관하지 않고 열 때마다 서버에 묻는다.
class RemoteNotificationRepository implements NotificationRepository {
  RemoteNotificationRepository(this._service, this._expiry);

  final NotificationService _service;
  final SessionExpiry _expiry;
  final _readChanges = StreamController<void>.broadcast();

  @override
  Stream<void> get readChanges => _readChanges.stream;

  @override
  Future<NotificationPage> fetchNotifications({required int page}) => _call(
    () async => (await _service.fetchNotifications(
      page: page,
      size: NotificationRepository.pageSize,
    )).toModel(),
  );

  @override
  Future<int> fetchUnreadCount() => _call(_service.fetchUnreadCount);

  @override
  Future<void> markRead(int id) async {
    await _call(() => _service.markRead(id));
    _readChanges.add(null);
  }

  @override
  Future<void> markAllRead() async {
    await _call(_service.markAllRead);
    _readChanges.add(null);
  }

  Future<T> _call<T>(Future<T> Function() request) =>
      callNotificationApi(request, _expiry);
}

/// 알림 API 오류를 [NotificationFailure]로 바꾼다. 알림 기능의 저장소가 함께 쓴다.
///
/// 탈퇴했거나 없는 회원(`AUTH_004`)이면 세션 만료를 알려 로그아웃한다.
/// 요청 중 계정이 바뀌었으면 새 세션을 끝내지 않도록 알리지 않는다.
Future<T> callNotificationApi<T>(
  Future<T> Function() request,
  SessionExpiry expiry,
) async {
  final generation = expiry.sessionGeneration;
  try {
    return await request();
  } on AppException catch (error) {
    final reason = notificationFailureReasonOf(error);
    if (reason == NotificationFailureReason.userNotFound &&
        generation == expiry.sessionGeneration) {
      expiry.notify('AUTH_004');
    }
    throw NotificationFailure(reason, error);
  } on FormatException catch (error) {
    throw NotificationFailure(NotificationFailureReason.unknown, error);
  } on TypeError catch (error) {
    // 필드 타입이 계약과 다르다.
    throw NotificationFailure(NotificationFailureReason.unknown, error);
  }
}

NotificationFailureReason notificationFailureReasonOf(
  AppException error,
) => switch (error) {
  NetworkException() => NotificationFailureReason.network,
  ApiException(code: 'NOTIFICATION_001') =>
    NotificationFailureReason.notificationMissing,
  ApiException(code: 'COMMON_004') => NotificationFailureReason.invalidInput,
  ApiException(code: 'AUTH_004') => NotificationFailureReason.userNotFound,
  ApiException() || UnknownApiException() => NotificationFailureReason.unknown,
};

/// dev 예시 모드(`MOCK_NOTIFICATIONS`)의 메모리 목록. 서버를 부르지 않는다.
///
/// 로그인 세션마다 새로 만들어 이전 계정의 읽음 상태가 남지 않는다 (app/providers.dart).
class DevNotificationRepository implements NotificationRepository {
  DevNotificationRepository([Iterable<AppNotification> initial = const []])
    : _items = [...initial]
        ..sort((a, b) => b.receivedAt.compareTo(a.receivedAt));

  final List<AppNotification> _items;
  final _readChanges = StreamController<void>.broadcast();

  @override
  Stream<void> get readChanges => _readChanges.stream;

  @override
  Future<NotificationPage> fetchNotifications({required int page}) async {
    const size = NotificationRepository.pageSize;
    final start = (page - 1) * size;
    return (
      items: _items.skip(start).take(size).toList(),
      hasNext: start + size < _items.length,
    );
  }

  @override
  Future<int> fetchUnreadCount() async =>
      _items.where((item) => !item.read).length;

  @override
  Future<void> markRead(int id) async {
    final index = _items.indexWhere((item) => item.id == id);
    if (index == -1) {
      throw const NotificationFailure(
        NotificationFailureReason.notificationMissing,
      );
    }
    _items[index] = _items[index].copyWith(read: true);
    _readChanges.add(null);
  }

  @override
  Future<void> markAllRead() async {
    for (var i = 0; i < _items.length; i++) {
      _items[i] = _items[i].copyWith(read: true);
    }
    _readChanges.add(null);
  }
}

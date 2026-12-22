import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/notifications/data/dto/notification_dto.dart';
import 'package:highfive/features/notifications/data/dto/notification_push_dto.dart';
import 'package:highfive/features/notifications/data/dto/notification_settings_dto.dart';
import 'package:highfive/features/notifications/data/repositories/notification_preferences_repository.dart';
import 'package:highfive/features/notifications/data/repositories/dev_notification_samples.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/data/repositories/push_token_repository.dart';
import 'package:highfive/features/notifications/data/services/notification_service.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/models/notification_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../fake_notification_repository.dart';

/// 서비스 대역. 다음 호출이 던질 오류를 테스트가 정한다.
class _FakeService implements NotificationService {
  Object? error;

  /// 있으면 요청 중에 부른다 (계정이 바뀐 상황).
  void Function()? during;

  Future<T> _answer<T>(T value) async {
    during?.call();
    if (error case final error?) throw error;
    return value;
  }

  @override
  Future<NotificationPageDto> fetchNotifications({
    required int page,
    required int size,
  }) => _answer(const NotificationPageDto());

  @override
  Future<int> fetchUnreadCount() => _answer(3);

  @override
  Future<void> markRead(int notificationId) => _answer(null);

  @override
  Future<void> markAllRead() => _answer(null);

  final sentTokens = <(String, String)>[];
  var deletedTokens = 0;

  @override
  Future<void> registerDeviceToken({
    required String token,
    required String platform,
  }) {
    sentTokens.add((token, platform));
    return _answer(null);
  }

  @override
  Future<void> deleteDeviceToken() {
    deletedTokens++;
    return _answer(null);
  }

  NotificationSettingsDto settings = const NotificationSettingsDto(
    chatEnabled: true,
    inviteEnabled: false,
    concertEnabled: true,
    ticketEnabled: false,
  );
  NotificationSettingsDto? sentSettings;

  @override
  Future<NotificationSettingsDto> fetchSettings() => _answer(settings);

  @override
  Future<NotificationSettingsDto> saveSettings(
    NotificationSettingsDto settings,
  ) {
    sentSettings = settings;
    return _answer(settings);
  }
}

ApiException _api(String code) => ApiException(statusCode: 400, code: code);

void main() {
  group('NotificationDto', () {
    Map<String, Object?> json({
      Object? category = 'INQUIRY',
      Object? targetType = 'CHAT_ROOM',
      Object? targetId = 42,
      Object? body = '오프비트가 문의했어요.',
    }) => {
      'id': 7,
      'category': category,
      'type': 'INQUIRY_RECEIVED',
      'title': '새 문의',
      'body': body,
      'targetType': targetType,
      'targetId': targetId,
      'isRead': false,
      'createdAt': '2026-12-09T10:30:00',
    };

    test('서버 값을 앱 알림으로 바꾼다', () {
      final item = NotificationDto.fromJson(json()).toModel();

      expect(item.id, 7);
      expect(item.category, NotificationCategory.inquiry);
      expect(item.title, '새 문의');
      expect(item.message, '오프비트가 문의했어요.');
      expect(item.target, (type: NotificationTargetType.chatRoom, id: 42));
      expect(item.read, isFalse);
      // 서울 10:30 = UTC 01:30
      expect(item.receivedAt, DateTime.utc(2026, 12, 9, 1, 30));
    });

    test('시각은 서울 시간으로 읽고, 시간대가 붙어 오면 그대로 읽는다', () {
      expect(
        seoulDateTime('2026-12-09T00:30:00'),
        DateTime.utc(2026, 12, 8, 15, 30),
      );
      expect(
        seoulDateTime('2026-12-09T00:30:00.123'),
        DateTime.utc(2026, 12, 8, 15, 30, 0, 123),
      );
      expect(
        seoulDateTime('2026-12-09T00:30:00Z'),
        DateTime.utc(2026, 12, 9, 0, 30),
      );
      expect(
        seoulDateTime('2026-12-09T09:30:00+09:00'),
        DateTime.utc(2026, 12, 9, 0, 30),
      );
    });

    test('푸시 data: 문자열 ID를 읽고, 대상 키가 없거나 모르면 대상 없음', () {
      final full = NotificationPushDto.fromData(const {
        'type': 'NOTICE_POSTED',
        'notificationId': '101',
        'targetType': 'CONCERT',
        'targetId': '12',
      });
      expect(full.notificationId, 101);
      expect(full.target, (type: NotificationTargetType.concertFeed, id: 12));

      final noTarget = NotificationPushDto.fromData(const {
        'type': 'CONCERT_DELETED',
        'notificationId': '102',
      });
      expect(noTarget.notificationId, 102);
      expect(noTarget.target, isNull);

      expect(
        NotificationPushDto.fromData(const {
          'targetType': 'FEED_POST',
          'targetId': '3',
        }).target,
        isNull,
      );
      expect(
        NotificationPushDto.fromData(const {
          'notificationId': 'abc',
          'targetType': 'BAND',
          'targetId': '',
        }),
        isA<NotificationPushDto>()
            .having((dto) => dto.notificationId, 'notificationId', isNull)
            .having((dto) => dto.target, 'target', isNull),
      );
      expect(
        NotificationPushDto.fromData(const {
          'targetType': 'TICKET_APPLICATION',
          'targetId': '7',
        }).target,
        (type: NotificationTargetType.ticketApplication, id: 7),
      );
    });

    test('서버 알림 종류마다 목록과 푸시가 같은 대상을 연다', () {
      const cases = {
        ('LEADER_DELEGATED', 'BAND'): NotificationTargetType.band,
        ('ACCOUNT_OWNER_ASSIGNED', 'CONCERT'):
            NotificationTargetType.concertTickets,
        ('CONCERT_INFO_UPDATED', 'CONCERT'): NotificationTargetType.concert,
        ('NOTIFY_APPLICANTS_REMINDER', 'CONCERT'):
            NotificationTargetType.concertTickets,
        ('NOTICE_POSTED', 'CONCERT'): NotificationTargetType.concertFeed,
        ('COMMENT_POSTED', 'CONCERT'): NotificationTargetType.concertFeed,
        ('SCHEDULE_CREATED', 'CONCERT'): NotificationTargetType.concertSchedule,
        ('CONCERT_INVITED', 'CONCERT'): NotificationTargetType.concert,
        ('CONCERT_TEAM_REMOVED', 'BAND'): NotificationTargetType.band,
        ('INQUIRY_RECEIVED', 'CHAT_ROOM'): NotificationTargetType.chatRoom,
        ('TICKET_CANCELED', 'TICKET_APPLICATION'):
            NotificationTargetType.ticketApplication,
        ('REFUND_REQUESTED', 'TICKET_APPLICATION'):
            NotificationTargetType.ticketApplication,
        // 앱보다 먼저 생긴 새 종류는 공연 정보 탭을 연다.
        ('NEW_CONCERT_NEWS', 'CONCERT'): NotificationTargetType.concert,
      };
      for (final MapEntry(key: (type, targetType), value: expected)
          in cases.entries) {
        final listed = NotificationDto.fromJson({
          ...json(targetType: targetType),
          'type': type,
          'targetId': 12,
        }).toModel();
        final pushed = NotificationPushDto.fromData({
          'type': type,
          'targetType': targetType,
          'targetId': '12',
        });
        expect(listed.target, (type: expected, id: 12), reason: type);
        expect(pushed.target, listed.target, reason: type);
      }
    });

    test('분류마다 칩이 정해진다', () {
      expect(
        {
          for (final category in ['INQUIRY', 'CONCERT_NEWS', 'TICKET', 'ROLE'])
            NotificationDto.fromJson(json(category: category))
                .toModel()
                .category,
        },
        {
          NotificationCategory.inquiry,
          NotificationCategory.concert,
          NotificationCategory.ticket,
          NotificationCategory.role,
        },
      );
    });

    test('본문이 없으면 빈 글자, 모르는 분류는 기타, 모르는 대상은 열지 않는다', () {
      final item = NotificationDto.fromJson(
        json(category: 'NEW_ONE', targetType: 'SOMETHING', body: null),
      ).toModel();

      expect(item.message, '');
      expect(item.category, NotificationCategory.other);
      expect(item.target, isNull);
    });

    test('대상 종류나 ID 중 하나라도 없으면 열지 않는다', () {
      expect(
        NotificationDto.fromJson(json(targetId: null)).toModel().target,
        isNull,
      );
      expect(
        NotificationDto.fromJson(json(targetType: null)).toModel().target,
        isNull,
      );
    });

    test('페이지는 다음 페이지가 있는지 남긴다', () {
      final page = NotificationPageDto.fromJson({
        'content': [json()],
        'page': 1,
        'size': 20,
        'totalElements': 21,
        'totalPages': 2,
        'hasNext': true,
      }).toModel();

      expect(page.items.single.id, 7);
      expect(page.hasNext, isTrue);
    });
  });

  group('RemoteNotificationRepository 오류', () {
    late _FakeService service;
    late SessionExpiry expiry;
    late List<String> expired;
    late RemoteNotificationRepository repository;
    var generation = 0;

    setUp(() {
      service = _FakeService();
      generation = 0;
      expiry = SessionExpiry(currentGeneration: () => generation);
      expired = [];
      expiry.stream.listen(expired.add);
      repository = RemoteNotificationRepository(service, expiry);
    });

    Future<NotificationFailureReason> reasonOf(Future<void> call) async {
      try {
        await call;
      } on NotificationFailure catch (failure) {
        return failure.reason;
      }
      fail('실패해야 한다');
    }

    test('코드마다 이유가 정해진다', () async {
      final cases = <Object, NotificationFailureReason>{
        const NetworkException(): NotificationFailureReason.network,
        _api('NOTIFICATION_001'): NotificationFailureReason.notificationMissing,
        _api('COMMON_004'): NotificationFailureReason.invalidInput,
        _api('COMMON_001'): NotificationFailureReason.unknown,
        const UnknownApiException(DioExceptionType.cancel):
            NotificationFailureReason.unknown,
        const FormatException('형식'): NotificationFailureReason.unknown,
      };
      for (final MapEntry(key: error, value: reason) in cases.entries) {
        service.error = error;
        expect(
          await reasonOf(repository.markRead(1)),
          reason,
          reason: '$error',
        );
      }
      expect(expired, isEmpty);
    });

    test('AUTH_004면 세션 만료를 알려 로그아웃한다', () async {
      service.error = _api('AUTH_004');

      expect(
        await reasonOf(repository.fetchUnreadCount()),
        NotificationFailureReason.userNotFound,
      );
      expect(expired, ['AUTH_004']);
    });

    test('요청 중 계정이 바뀌었으면 AUTH_004여도 새 세션을 끝내지 않는다', () async {
      service
        ..error = _api('AUTH_004')
        ..during = () => generation++;

      await reasonOf(repository.fetchNotifications(page: 1));

      expect(expired, isEmpty);
    });

    test('성공하면 서비스 값을 그대로 돌려준다', () async {
      expect(await repository.fetchUnreadCount(), 3);
      expect((await repository.fetchNotifications(page: 1)).items, isEmpty);
    });
  });

  group('RemoteNotificationPreferencesRepository', () {
    late _FakeService service;
    late List<String> expired;
    late RemoteNotificationPreferencesRepository repository;

    setUp(() {
      SharedPreferencesAsyncPlatform.instance =
          InMemorySharedPreferencesAsync.empty();
      service = _FakeService();
      final expiry = SessionExpiry();
      expired = [];
      expiry.stream.listen(expired.add);
      repository = RemoteNotificationPreferencesRepository(
        service,
        expiry,
        SharedPreferencesAsync(),
      );
    });

    test('서버 4개 값을 종류별 토글로 바꾼다', () async {
      final loaded = await repository.load();

      expect(loaded.isOn(NotificationTopic.chat), isTrue);
      expect(loaded.isOn(NotificationTopic.invitation), isFalse);
      expect(loaded.isOn(NotificationTopic.concert), isTrue);
      expect(loaded.isOn(NotificationTopic.payment), isFalse);
    });

    test('저장은 4개를 모두 보내고 서버가 돌려준 값을 쓴다', () async {
      final saved = await repository.save(
        NotificationPreferences.all(enabled: false),
      );

      expect(service.sentSettings!.toJson(), {
        'chatEnabled': false,
        'inviteEnabled': false,
        'concertEnabled': false,
        'ticketEnabled': false,
      });
      expect(saved.anyOn, isFalse);
    });

    test('COMMON_004·AUTH_004를 나눈다. AUTH_004면 로그아웃시킨다', () async {
      service.error = _api('COMMON_004');
      await expectLater(
        repository.save(const NotificationPreferences()),
        throwsA(
          isA<NotificationFailure>().having(
            (f) => f.reason,
            'reason',
            NotificationFailureReason.invalidInput,
          ),
        ),
      );
      service.error = _api('AUTH_004');
      await expectLater(
        repository.load(),
        throwsA(
          isA<NotificationFailure>().having(
            (f) => f.reason,
            'reason',
            NotificationFailureReason.userNotFound,
          ),
        ),
      );
      expect(expired, ['AUTH_004']);
    });

    test('허용 팝업을 물었는지는 기기에 남긴다', () async {
      expect(await repository.wasPermissionAsked(), isFalse);
      await repository.markPermissionAsked();
      expect(await repository.wasPermissionAsked(), isTrue);
    });
  });

  group('RemotePushTokenRepository', () {
    late _FakeService service;
    late List<String> expired;

    setUp(() {
      service = _FakeService();
      expired = [];
    });

    RemotePushTokenRepository repository(PushPlatform platform) {
      final expiry = SessionExpiry();
      expiry.stream.listen(expired.add);
      return RemotePushTokenRepository(service, expiry, platform);
    }

    test('토큰과 기기 종류를 보내고, 해제는 DELETE를 부른다', () async {
      await repository(PushPlatform.ios).register('fcm-a');
      await repository(PushPlatform.android).register('fcm-b');
      await repository(PushPlatform.ios).unregister();

      expect(service.sentTokens, [('fcm-a', 'IOS'), ('fcm-b', 'ANDROID')]);
      expect(service.deletedTokens, 1);
    });

    test('COMMON_004는 입력 오류, AUTH_004는 로그아웃시킨다', () async {
      service.error = _api('COMMON_004');
      await expectLater(
        repository(PushPlatform.ios).register('x'),
        throwsA(
          isA<NotificationFailure>().having(
            (f) => f.reason,
            'reason',
            NotificationFailureReason.invalidInput,
          ),
        ),
      );
      expect(expired, isEmpty);

      service.error = _api('AUTH_004');
      await expectLater(
        repository(PushPlatform.ios).unregister(),
        throwsA(isA<NotificationFailure>()),
      );
      expect(expired, ['AUTH_004']);
    });
  });

  group('DevNotificationRepository', () {
    test('페이지로 자르고 안 읽은 수를 센다', () async {
      final repository = DevNotificationRepository([
        for (var i = 1; i <= 25; i++) testNotification(i, read: i > 3),
      ]);

      final first = await repository.fetchNotifications(page: 1);
      final second = await repository.fetchNotifications(page: 2);

      expect(first.items, hasLength(20));
      expect(first.hasNext, isTrue);
      expect(second.items, hasLength(5));
      expect(second.hasNext, isFalse);
      expect(await repository.fetchUnreadCount(), 3);
    });

    test('읽음·모두 읽음을 기억하고 없는 알림은 NOTIFICATION_001처럼 실패한다', () async {
      final repository = DevNotificationRepository(
        devNotificationSamples(testNow),
      );

      await repository.markRead(1);
      expect(await repository.fetchUnreadCount(), 2);
      await expectLater(
        repository.markRead(999),
        throwsA(
          isA<NotificationFailure>().having(
            (failure) => failure.reason,
            'reason',
            NotificationFailureReason.notificationMissing,
          ),
        ),
      );

      await repository.markAllRead();
      expect(await repository.fetchUnreadCount(), 0);
    });

    test('예시는 최신순이다', () async {
      final page = await DevNotificationRepository(
        devNotificationSamples(testNow).reversed,
      ).fetchNotifications(page: 1);

      expect(page.items.first.id, 1);
    });
  });
}

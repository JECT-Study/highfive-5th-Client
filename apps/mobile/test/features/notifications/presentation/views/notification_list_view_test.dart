import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_list_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/list/notification_row.dart';

final _now = DateTime(2026, 12, 2, 12);

AppNotification _item(String id, NotificationKind kind, {bool read = false}) =>
    AppNotification(
      id: id,
      kind: kind,
      message: '알림 $id',
      receivedAt: _now,
      read: read,
    );

/// 처음 한 번은 불러오기에 실패한다.
class _FlakyRepository extends SessionNotificationRepository {
  _FlakyRepository(super.initial);

  var _failed = false;

  @override
  Future<List<AppNotification>> fetchNotifications() async {
    if (!_failed) {
      _failed = true;
      throw StateError('불러오기 실패');
    }
    return super.fetchNotifications();
  }
}

Future<void> _pump(
  WidgetTester tester,
  NotificationRepository repository, {
  VoidCallback? onBack,
}) async {
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationRepositoryProvider.overrideWithValue(repository),
        notificationClockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: NotificationListView(onBack: onBack ?? () {}),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

NotificationRow _row(WidgetTester tester, String id) =>
    tester.widget(find.byKey(ValueKey('notifications_row_$id')));

void main() {
  testWidgets('알림이 없으면 빈 안내만 보이고 모두 읽음은 없다', (tester) async {
    await _pump(tester, SessionNotificationRepository());

    expect(find.byKey(NotificationListView.emptyKey), findsOneWidget);
    expect(find.byKey(NotificationListView.markAllReadKey), findsNothing);
    expect(find.byType(NotificationRow), findsNothing);
  });

  testWidgets('칩을 누르면 그 종류의 알림만 남는다', (tester) async {
    await _pump(
      tester,
      SessionNotificationRepository([
        _item('inquiry', NotificationKind.inquiry),
        _item('ticket', NotificationKind.ticketCanceled),
      ]),
    );
    expect(find.byType(NotificationRow), findsNWidgets(2));

    await tester.tap(find.byKey(const ValueKey('notifications_chip_ticket')));
    await tester.pump();

    expect(
      find.byKey(const ValueKey('notifications_row_ticket')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('notifications_row_inquiry')),
      findsNothing,
    );
  });

  testWidgets('한 줄을 누르면 읽음, 모두 읽음을 누르면 전부 읽음이 된다', (tester) async {
    await _pump(
      tester,
      SessionNotificationRepository([
        _item('a', NotificationKind.inquiry),
        _item('b', NotificationKind.notice),
      ]),
    );
    expect(_row(tester, 'a').unread, isTrue);

    await tester.tap(find.byKey(const ValueKey('notifications_row_a')));
    await tester.pump();
    expect(_row(tester, 'a').unread, isFalse);
    expect(_row(tester, 'b').unread, isTrue);

    await tester.tap(find.byKey(NotificationListView.markAllReadKey));
    await tester.pump();
    expect(_row(tester, 'b').unread, isFalse);
    final button = tester.widget<TextButton>(
      find.byKey(NotificationListView.markAllReadKey),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('뒤로 버튼은 onBack을 부른다', (tester) async {
    var backs = 0;
    await _pump(tester, SessionNotificationRepository(), onBack: () => backs++);

    await tester.tap(find.byTooltip('뒤로'));

    expect(backs, 1);
  });

  testWidgets('불러오지 못하면 다시 시도로 다시 읽는다', (tester) async {
    await _pump(
      tester,
      _FlakyRepository([_item('a', NotificationKind.inquiry)]),
    );
    expect(find.byKey(NotificationListView.failureKey), findsOneWidget);
    expect(find.byKey(NotificationListView.markAllReadKey), findsNothing);

    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationListView.failureKey), findsNothing);
    expect(find.byKey(const ValueKey('notifications_row_a')), findsOneWidget);
  });

  testWidgets('고른 칩에 알림이 없으면 칩은 남고 안내를 보인다', (tester) async {
    await _pump(
      tester,
      SessionNotificationRepository([_item('a', NotificationKind.inquiry)]),
    );

    await tester.tap(find.byKey(const ValueKey('notifications_chip_ticket')));
    await tester.pump();

    expect(find.byType(NotificationRow), findsNothing);
    expect(find.byType(EmptyView), findsOneWidget);
    expect(find.byKey(NotificationListView.emptyKey), findsNothing);
    expect(
      find.byKey(const ValueKey('notifications_chip_all')),
      findsOneWidget,
    );
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/notifications/data/repositories/notification_repository.dart';
import 'package:highfive/features/notifications/models/app_notification.dart';
import 'package:highfive/features/notifications/models/notification_failure.dart';
import 'package:highfive/features/notifications/presentation/providers/notification_providers.dart';
import 'package:highfive/features/notifications/presentation/views/notification_list_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/empty_view.dart';
import 'package:highfive/shared/widgets/list/notification_row.dart';

import '../../fake_notification_repository.dart';

const _failure = NotificationFailure(NotificationFailureReason.network);

Future<void> _pump(
  WidgetTester tester,
  NotificationRepository repository, {
  VoidCallback? onBack,
  ValueChanged<NotificationTarget>? onOpenTarget,
}) async {
  addTearDown(() => tester.pumpWidget(const SizedBox.shrink()));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        notificationRepositoryProvider.overrideWithValue(repository),
        notificationClockProvider.overrideWithValue(() => testNow),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: NotificationListView(
          onBack: onBack ?? () {},
          onOpenTarget: onOpenTarget,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 첫 페이지 끝이 처음부터 보이지 않을 만큼 낮은 화면.
void _shortScreen(WidgetTester tester) {
  tester.view
    ..physicalSize = const Size(800, 300)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

Finder _rowFinder(int id) => find.byKey(ValueKey('notifications_row_$id'));

NotificationRow _row(WidgetTester tester, int id) =>
    tester.widget(_rowFinder(id));

void main() {
  testWidgets('알림이 없으면 빈 안내만 보이고 모두 읽음은 없다', (tester) async {
    await _pump(tester, FakeNotificationRepository());

    expect(find.byKey(NotificationListView.emptyKey), findsOneWidget);
    expect(find.byKey(NotificationListView.markAllReadKey), findsNothing);
    expect(find.byType(NotificationRow), findsNothing);
  });

  testWidgets('서버 제목과 본문을 보이고, 칩을 누르면 그 분류만 남는다', (tester) async {
    await _pump(
      tester,
      FakeNotificationRepository([
        testNotification(1),
        testNotification(2, category: NotificationCategory.ticket),
      ]),
    );
    expect(find.byType(NotificationRow), findsNWidgets(2));
    expect(_row(tester, 1).title, '제목 1');
    expect(_row(tester, 1).message, '알림 1');

    await tester.tap(find.byKey(const ValueKey('notifications_chip_ticket')));
    await tester.pump();

    expect(_rowFinder(2), findsOneWidget);
    expect(_rowFinder(1), findsNothing);
  });

  testWidgets('한 줄을 누르면 읽음이 되고 대상을 연다. 대상이 없으면 읽음만 바꾼다', (tester) async {
    final opened = <NotificationTarget>[];
    final repository = FakeNotificationRepository([
      testNotification(
        1,
        target: (type: NotificationTargetType.concert, id: 5),
      ),
      testNotification(2),
    ]);
    await _pump(tester, repository, onOpenTarget: opened.add);
    expect(_row(tester, 1).unread, isTrue);

    await tester.tap(_rowFinder(1));
    await tester.pump();
    await tester.tap(_rowFinder(2));
    await tester.pump();

    expect(opened, [(type: NotificationTargetType.concert, id: 5)]);
    expect(_row(tester, 1).unread, isFalse);
    expect(_row(tester, 2).unread, isFalse);
    expect(repository.markReadIds, [1, 2]);
  });

  testWidgets('모두 읽음을 누르면 전부 읽음이 되고 버튼이 꺼진다', (tester) async {
    await _pump(
      tester,
      FakeNotificationRepository([testNotification(1), testNotification(2)]),
    );

    await tester.tap(find.byKey(NotificationListView.markAllReadKey));
    await tester.pump();

    expect(_row(tester, 1).unread, isFalse);
    expect(_row(tester, 2).unread, isFalse);
    final button = tester.widget<TextButton>(
      find.byKey(NotificationListView.markAllReadKey),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('모두 읽음이 실패하면 안내를 띄우고 안 읽음은 그대로다', (tester) async {
    await _pump(
      tester,
      FakeNotificationRepository([testNotification(1)])
        ..markAllError = _failure,
    );

    await tester.tap(find.byKey(NotificationListView.markAllReadKey));
    await tester.pump();

    expect(find.byType(AppNotice), findsOneWidget);
    expect(_row(tester, 1).unread, isTrue);
    await tester.pumpAndSettle(const Duration(seconds: 5));
  });

  testWidgets('뒤로 버튼은 onBack을 부른다', (tester) async {
    var backs = 0;
    await _pump(tester, FakeNotificationRepository(), onBack: () => backs++);

    await tester.tap(find.byTooltip('뒤로'));

    expect(backs, 1);
  });

  testWidgets('불러오지 못하면 다시 시도로 다시 읽는다', (tester) async {
    await _pump(
      tester,
      FakeNotificationRepository([testNotification(1)])
        ..fetchErrors.add(_failure),
    );
    expect(find.byKey(NotificationListView.failureKey), findsOneWidget);
    expect(find.byKey(NotificationListView.markAllReadKey), findsNothing);

    await tester.tap(find.byType(AppButton));
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationListView.failureKey), findsNothing);
    expect(_rowFinder(1), findsOneWidget);
  });

  testWidgets('고른 칩에 알림이 없으면 칩은 남고 안내를 보인다', (tester) async {
    await _pump(tester, FakeNotificationRepository([testNotification(1)]));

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

  testWidgets('목록 끝까지 내리면 다음 페이지를 읽는다', (tester) async {
    _shortScreen(tester);
    final repository = FakeNotificationRepository([
      for (var i = 1; i <= 25; i++) testNotification(i),
    ]);
    await _pump(tester, repository);
    expect(repository.fetchedPages, [1]);

    await tester.scrollUntilVisible(
      _rowFinder(25),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(repository.fetchedPages, [1, 2]);
    expect(_rowFinder(25), findsOneWidget);
  });

  testWidgets('칩으로 거른 짧은 목록도 끝이 보이면 다음 페이지를 읽는다', (tester) async {
    _shortScreen(tester);
    final repository = FakeNotificationRepository([
      for (var i = 1; i <= 20; i++) testNotification(i),
      testNotification(21, category: NotificationCategory.ticket),
    ]);
    await _pump(tester, repository);

    await tester.tap(find.byKey(const ValueKey('notifications_chip_ticket')));
    await tester.pumpAndSettle();

    expect(repository.fetchedPages, [1, 2]);
    expect(_rowFinder(21), findsOneWidget);
  });

  testWidgets('다음 페이지가 실패하면 더 불러오기로 다시 읽는다', (tester) async {
    _shortScreen(tester);
    final repository = FakeNotificationRepository([
      for (var i = 1; i <= 25; i++) testNotification(i),
    ]);
    await _pump(tester, repository);
    repository.fetchErrors.add(_failure);

    await tester.tap(find.byKey(const ValueKey('notifications_chip_ticket')));
    await tester.pumpAndSettle();
    expect(find.byKey(NotificationListView.loadMoreRetryKey), findsOneWidget);

    await tester.tap(find.byKey(NotificationListView.loadMoreRetryKey));
    await tester.pumpAndSettle();

    expect(find.byKey(NotificationListView.loadMoreRetryKey), findsNothing);
    expect(repository.fetchedPages, [1, 2, 2]);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/app.dart';
import 'package:highfive/app/env.dart';
import 'package:highfive/app/providers.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/dev_gallery/presentation/views/sections/gallery_item.dart';
import 'package:highfive/features/dev_gallery/presentation/views/sections/qr_gallery_section.dart';
import 'package:highfive/features/dev_gallery/presentation/views/widget_gallery_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_chip.dart';
import 'package:highfive/shared/widgets/app_top_bar.dart';
import 'package:highfive/shared/widgets/error_view.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

Future<void> _pumpApp(WidgetTester tester, Flavor flavor) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appEnvProvider.overrideWithValue(
          AppEnv(
            flavor: flavor,
            apiBaseUrl: 'http://localhost',
            kakaoNativeAppKey: 'test',
            googleIosClientId: 'test',
            googleServerClientId: 'test',
          ),
        ),
      ],
      child: const HighfiveApp(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('320x568의 갤러리 링크는 내용과 스크롤하고 IME 300에서도 입력이 보인다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: WidgetGalleryView(
          initialFolder: 'generic',
          onOpenHome: () {},
          onOpenEntry: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    final homeLink = find.byKey(const ValueKey('home_demo_link'));
    final entryLink = find.byKey(const ValueKey('entry_demo_link'));
    final homeTop = tester.getTopLeft(homeLink).dy;
    final entryTop = tester.getTopLeft(entryLink).dy;
    final list = find.byType(ListView).first;

    await tester.drag(list, const Offset(0, -48));
    await tester.pumpAndSettle();

    expect(tester.getTopLeft(homeLink).dy, lessThan(homeTop));
    expect(tester.getTopLeft(entryLink).dy, lessThan(entryTop));
    final input = find.byKey(const ValueKey('gallery_name_input'));
    await tester.scrollUntilVisible(
      input,
      200,
      scrollable: find
          .descendant(of: list, matching: find.byType(Scrollable))
          .first,
    );
    await tester.showKeyboard(input);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    await tester.ensureVisible(input);
    await tester.pumpAndSettle();
    await tester.enterText(input, 'synthetic');
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isTrue);
    final editable = tester.widget<EditableText>(
      find.descendant(of: input, matching: find.byType(EditableText)),
    );
    expect(editable.focusNode.hasFocus, isTrue);
    expect(editable.controller.text, 'synthetic');
    final inputBounds = tester.getRect(input);
    final viewport = tester.getRect(list);
    expect(inputBounds.top, greaterThanOrEqualTo(viewport.top));
    expect(inputBounds.bottom, lessThanOrEqualTo(viewport.bottom));
    expect(inputBounds.bottom, lessThanOrEqualTo(268));
    expect(tester.takeException(), isNull);
  });

  testWidgets('dev에서 DEV 띠를 길게 누르면 위젯 모음이 열린다', (tester) async {
    await _pumpApp(tester, Flavor.dev);

    await tester.longPress(find.byKey(const ValueKey('app_devGalleryEntry')));
    await tester.pumpAndSettle();

    expect(find.byType(WidgetGalleryView), findsOneWidget);
  });

  testWidgets('DEV 입구는 안전 영역을 따라가고 짧은 탭은 아래 앱바로 전달한다', (tester) async {
    tester.view
      ..physicalSize = const Size(466, 678)
      ..devicePixelRatio = 1
      ..padding = const FakeViewPadding(left: 84, top: 34);
    addTearDown(tester.view.reset);
    await _pumpApp(tester, Flavor.dev);
    final entry = find.byKey(const ValueKey('app_devGalleryEntry'));
    expect(tester.getTopLeft(entry), const Offset(84, 34));
    expect(find.byType(Banner), findsOneWidget);
    await tester.longPress(entry);
    await tester.pumpAndSettle();
    final gallery = find.byType(WidgetGalleryView);
    expect(gallery, findsOneWidget);
    final list = find
        .descendant(of: gallery, matching: find.byType(ListView))
        .first;
    expect(tester.getRect(list).left, 84);
    expect(tester.getRect(list).right, 466);

    tester.view.padding = const FakeViewPadding(right: 84, bottom: 34);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(entry), Offset.zero);
    expect(tester.getRect(list).left, 0);
    expect(tester.getRect(list).right, 382);
    expect(tester.getRect(list).bottom, 644);
    final back = find
        .descendant(of: gallery, matching: find.byType(AppIconButton))
        .first;
    expect(tester.getRect(entry).contains(tester.getCenter(back)), isTrue);
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(gallery, findsNothing);
  });

  testWidgets('prod에는 위젯 모음 입구가 없다', (tester) async {
    await _pumpApp(tester, Flavor.prod);

    expect(find.byKey(const ValueKey('app_devGalleryEntry')), findsNothing);
    final scope = ProviderScope.containerOf(
      tester.element(find.byType(HighfiveApp)),
    );
    final routes = scope
        .read(routerProvider)
        .configuration
        .routes
        .whereType<GoRoute>();
    expect(
      routes.map((route) => route.path),
      isNot(contains(AppRoutes.devVenueMap)),
    );
  });

  testWidgets('로그인 전 개발 갤러리에서 지도를 열 때 SDK를 초기화하고 실패 후 재시도한다', (tester) async {
    final messenger = tester.binding.defaultBinaryMessenger;
    final sdk = ChannelType.sdk.channel;
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(sdk, (call) async {
      calls.add(call);
      throw PlatformException(code: 'unavailable');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(sdk, null));

    await _pumpApp(tester, Flavor.dev);
    await tester.longPress(find.byKey(const ValueKey('app_devGalleryEntry')));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    final link = find.byKey(const ValueKey('venue_map_link'));
    await tester.ensureVisible(link);
    await tester.tap(link);
    await tester.pumpAndSettle();
    expect(calls.single.method, 'initialize');
    expect(calls.single.arguments, {'appKey': 'test'});
    final error = find.byType(ErrorView);
    expect(
      GoRouterState.of(tester.element(error)).matchedLocation,
      AppRoutes.devVenueMap,
    );
    tester.widget<ErrorView>(error).onAction();
    await tester.pumpAndSettle();
    expect(calls, hasLength(2));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(WidgetGalleryView), findsOneWidget);
  });

  testWidgets('폴더 칩을 누르면 그 폴더의 컴포넌트만 보여준다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const WidgetGalleryView()),
    );

    await tester.tap(find.widgetWithText(AppChip, 'qr'));
    await tester.pumpAndSettle();

    expect(find.byType(QrGallerySection), findsOneWidget);
    expect(
      find.widgetWithText(GalleryFolderHeader, 'shared/widgets/'),
      findsNothing,
    );
  });

  testWidgets('initialFolder로 처음 보여 줄 폴더를 정한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const WidgetGalleryView(initialFolder: 'qr'),
      ),
    );

    expect(find.byType(QrGallerySection), findsOneWidget);
    expect(find.byType(GalleryFolderHeader), findsOneWidget);
  });

  testWidgets('좁은 화면(320)에서 모든 폴더를 한 번에 그려도 넘침 오류가 없다', (tester) async {
    // 목록 전체가 한 번에 그려지도록 화면을 아주 길게 잡는다.
    tester.view.physicalSize = const Size(320, 60000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(theme: AppTheme.light, home: const WidgetGalleryView()),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(GalleryFolderHeader), findsNWidgets(7));
  });
}

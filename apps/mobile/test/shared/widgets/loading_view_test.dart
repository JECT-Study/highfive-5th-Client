import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_spacing.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_skeleton.dart';
import 'package:highfive/shared/widgets/loading_view.dart';

typedef _Make = Widget Function({EdgeInsetsGeometry? padding});

/// 스켈레톤 5종. padding을 안 넘기면 각 생성자의 기본값을 쓴다.
final _variants = <String, _Make>{
  'avatarList': ({padding}) => padding == null
      ? const LoadingView.avatarList()
      : LoadingView.avatarList(padding: padding),
  'posterList': ({padding}) => padding == null
      ? const LoadingView.posterList()
      : LoadingView.posterList(padding: padding),
  'cardList': ({padding}) => padding == null
      ? const LoadingView.cardList()
      : LoadingView.cardList(padding: padding),
  'detail': ({padding}) => padding == null
      ? const LoadingView.detail()
      : LoadingView.detail(padding: padding),
  'card': ({padding}) => padding == null
      ? const LoadingView.card()
      : LoadingView.card(padding: padding),
};

const _parentKey = Key('loadingViewParent');

/// 높이가 정해진 두 부모가 실제로 받아야 할 크기.
const _boundedSizes = <String, Size>{
  '320x120 상자': Size(320, 120),
  '320x640 상자': Size(320, 640),
};

/// 같은 변형을 놓는 부모 4가지.
final _parents = <String, Widget Function(Widget)>{
  '320x120 상자': (child) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(key: _parentKey, width: 320, height: 120, child: child),
  ),
  '320x640 상자': (child) => Align(
    alignment: Alignment.topLeft,
    child: SizedBox(key: _parentKey, width: 320, height: 640, child: child),
  ),
  'ListView(무한 높이)': (child) => ListView(children: [child]),
  'SliverFillRemaining(hasScrollBody: false)': (child) => CustomScrollView(
    slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
  ),
};

/// 기본 테스트 화면(800x600)보다 큰 640 높이 부모가 잘리지 않도록 화면을 키운다.
Future<void> _pump(WidgetTester tester, Widget body) {
  tester.view.physicalSize = const Size(800, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(body: body),
    ),
  );
}

/// 목록 줄 하나마다 한 개씩 있는 대표 자리(프로필 44, 포스터 폭 109, 글쓴이 사진 32).
Finder _rowMarker({required double width}) => find.byWidgetPredicate(
  (widget) => widget is AppSkeletonBox && widget.width == width,
);

void main() {
  testWidgets('기본 생성자는 진행 표시만 그리고 스켈레톤·컨트롤은 없다', (tester) async {
    await _pump(tester, const LoadingView());

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(AppSkeleton), findsNothing);
    expect(find.byType(AppSkeletonBox), findsNothing);
    expect(find.byType(AppButton), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('기본 생성자는 AppColors만 있는 테마에서도 AppTextStyles 없이 그려진다', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(extensions: [AppTheme.light.extension<AppColors>()!]),
        home: const Scaffold(body: LoadingView()),
      ),
    );

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final variant in _variants.entries) {
    group('LoadingView.${variant.key}', () {
      testWidgets('스켈레톤을 그리고 진행 표시·컨트롤은 없다', (tester) async {
        await _pump(tester, variant.value());

        expect(find.byType(AppSkeleton), findsOneWidget);
        expect(find.byType(AppSkeletonBox), findsWidgets);
        expect(find.byType(CircularProgressIndicator), findsNothing);
        expect(find.byType(AppButton), findsNothing);
        expect(find.byType(Text), findsNothing);
      });

      for (final parent in _parents.entries) {
        testWidgets('${parent.key} 안에서 예외가 없다', (tester) async {
          await _pump(tester, parent.value(variant.value()));
          await tester.pump(const Duration(milliseconds: 450));

          expect(find.byType(AppSkeleton), findsOneWidget);
          expect(tester.takeException(), isNull);
          final expectedSize = _boundedSizes[parent.key];
          if (expectedSize != null) {
            expect(tester.getSize(find.byKey(_parentKey)), expectedSize);
          }
        });
      }

      testWidgets('기본 여백은 좌우 x5, EdgeInsets.zero면 0이다', (tester) async {
        final first = find.byType(AppSkeletonBox).first;

        await _pump(tester, _parents['320x640 상자']!(variant.value()));
        expect(tester.getTopLeft(first).dx, AppSpacing.x5);

        await _pump(
          tester,
          _parents['320x640 상자']!(variant.value(padding: EdgeInsets.zero)),
        );
        expect(tester.getTopLeft(first).dx, 0);
      });
    });
  }

  group('목록 줄 수', () {
    testWidgets('기본값은 avatarList 6, posterList 5, cardList 4줄이다', (
      tester,
    ) async {
      Future<void> pumpBox(Widget child) =>
          _pump(tester, _parents['320x640 상자']!(child));

      await pumpBox(const LoadingView.avatarList());
      expect(_rowMarker(width: 44), findsNWidgets(6));

      await pumpBox(const LoadingView.posterList());
      expect(_rowMarker(width: 109), findsNWidgets(5));

      await pumpBox(const LoadingView.cardList());
      expect(_rowMarker(width: 32), findsNWidgets(4));
    });

    testWidgets('count: 2면 세 목록 모두 2줄이다', (tester) async {
      Future<void> pumpBox(Widget child) =>
          _pump(tester, _parents['320x640 상자']!(child));

      await pumpBox(const LoadingView.avatarList(count: 2));
      expect(_rowMarker(width: 44), findsNWidgets(2));

      await pumpBox(const LoadingView.posterList(count: 2));
      expect(_rowMarker(width: 109), findsNWidgets(2));

      await pumpBox(const LoadingView.cardList(count: 2));
      expect(_rowMarker(width: 32), findsNWidgets(2));
    });
  });
}

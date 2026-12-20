import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/shared/theme/app_colors.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/show/show_team_avatar.dart';

Future<void> _pump(WidgetTester tester, Widget child) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: Center(child: child)),
  ),
);

ImageProvider _drawnImage(WidgetTester tester) {
  final box = tester.widget<Container>(
    find.byType(Container, skipOffstage: false).first,
  );
  final decoration = box.decoration! as BoxDecoration;
  return decoration.image!.image;
}

void main() {
  testWidgets('네트워크 사진은 그리는 크기에 맞춰 줄여 디코딩한다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3),
          child: const Offstage(
            child: ShowTeamAvatar(
              image: NetworkImage('https://example.invalid/a.jpg'),
            ),
          ),
        ),
      ),
    );

    final image = _drawnImage(tester);
    expect(image, isA<ResizeImage>());
    expect((image as ResizeImage).width, 288);
  });

  testWidgets('이미 크기를 정한 사진은 다시 감싸지 않는다', (tester) async {
    const sized = ResizeImage(
      NetworkImage('https://example.invalid/a.jpg'),
      width: 96,
      height: 96,
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: MediaQuery(
          data: const MediaQueryData(devicePixelRatio: 3),
          child: const Offstage(child: ShowTeamAvatar(image: sized)),
        ),
      ),
    );

    expect(identical(_drawnImage(tester), sized), isTrue);
  });

  testWidgets('주최 배지는 hostLabel이 있을 때만 보인다', (tester) async {
    await _pump(tester, const ShowTeamAvatar(name: '소음공장', hostLabel: '주최'));
    expect(find.text('주최'), findsOneWidget);
    expect(find.text('소음공장'), findsOneWidget);

    await _pump(tester, const ShowTeamAvatar(name: '소음공장'));
    expect(find.text('주최'), findsNothing);
  });

  testWidgets('모집 중이면 hostLabel이 있어도 배지를 숨긴다', (tester) async {
    await _pump(
      tester,
      const ShowTeamAvatar(name: '모집 중', hostLabel: '주최', recruiting: true),
    );

    expect(find.text('주최'), findsNothing);
    expect(find.text('모집 중'), findsOneWidget);
  });

  testWidgets('배지·빈자리 이름 색을 넘기지 않으면 기존 색, 넘기면 그 색으로 그린다', (tester) async {
    final colors = AppTheme.light.extension<AppColors>()!;
    Color? badge() =>
        (tester
                    .widget<DecoratedBox>(
                      find
                          .ancestor(
                            of: find.text('주최'),
                            matching: find.byType(DecoratedBox),
                          )
                          .first,
                    )
                    .decoration
                as BoxDecoration)
            .color;
    Color? recruitingName() =>
        tester.widget<Text>(find.text('모집 중')).style?.color;

    await _pump(tester, const ShowTeamAvatar(name: '소음공장', hostLabel: '주최'));
    expect(badge(), colors.gray800);
    await _pump(tester, const ShowTeamAvatar(name: '모집 중', recruiting: true));
    expect(recruitingName(), colors.labelAlternative);

    await _pump(
      tester,
      const ShowTeamAvatar(
        name: '소음공장',
        hostLabel: '주최',
        hostBadgeColor: Color(0xFF000001),
      ),
    );
    expect(badge(), const Color(0xFF000001));
    await _pump(
      tester,
      const ShowTeamAvatar(
        name: '모집 중',
        recruiting: true,
        recruitingNameColor: Color(0xFF000002),
      ),
    );
    expect(recruitingName(), const Color(0xFF000002));
  });
}

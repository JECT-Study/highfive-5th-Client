import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/performances/presentation/widgets/recruit_post_manage_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';

Future<ValueNotifier<RecruitPostManageChoice?>> _open(
  WidgetTester tester, {
  required bool closed,
}) async {
  final result = ValueNotifier<RecruitPostManageChoice?>(null);
  addTearDown(result.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                result.value = await showRecruitPostManageSheet(
                  context,
                  concertTitle: '겨울 합동공연',
                  closed: closed,
                ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return result;
}

bool _enabled(WidgetTester tester, RecruitPostManageChoice choice) =>
    tester
        .widget<InkWell>(find.byKey(RecruitPostManageSheet.choiceKey(choice)))
        .onTap !=
    null;

void main() {
  testWidgets('모집 중인 공고는 세 가지를 모두 고를 수 있다', (tester) async {
    final result = await _open(tester, closed: false);

    for (final choice in RecruitPostManageChoice.values) {
      expect(_enabled(tester, choice), isTrue, reason: choice.name);
    }
    await tester.tap(
      find.byKey(
        RecruitPostManageSheet.choiceKey(RecruitPostManageChoice.close),
      ),
    );
    await tester.pumpAndSettle();
    expect(result.value, RecruitPostManageChoice.close);
  });

  testWidgets('마감된 공고는 삭제만 고를 수 있다', (tester) async {
    await _open(tester, closed: true);

    expect(_enabled(tester, RecruitPostManageChoice.edit), isFalse);
    expect(_enabled(tester, RecruitPostManageChoice.close), isFalse);
    expect(_enabled(tester, RecruitPostManageChoice.delete), isTrue);
  });
}

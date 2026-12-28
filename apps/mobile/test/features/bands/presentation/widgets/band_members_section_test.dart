import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/widgets/band_members_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';

const _me = BandMember(userId: 1, nickname: '나', isLeader: true);

Future<void> _pump(WidgetTester tester, BandProfile profile) =>
    tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: BandMembersSection(profile: profile),
          ),
        ),
      ),
    );

void main() {
  testWidgets('내 밴드에 팀원이 없어도 공유 버튼은 그리지 않는다 (위 밴드 정보의 버튼 하나만 쓴다)', (
    tester,
  ) async {
    await _pump(
      tester,
      const BandProfile(
        bandId: 12,
        name: '소음공장',
        isMyBand: true,
        inviteCode: 'A7K2',
        members: [_me],
      ),
    );

    expect(
      find.descendant(
        of: find.byType(BandMembersSection),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
      findsNothing,
    );
  });
}

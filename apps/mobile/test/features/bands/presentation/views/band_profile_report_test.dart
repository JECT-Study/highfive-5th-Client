import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_profile_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_report_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';

const _other = 9001; // 오프비트: 서버가 isMyBand false로 준 다른 팀
const _mine = 3; // 새벽세시: 내 밴드
final _otherProfile = FakeBandProfileRepository.devProfiles[_other]!;

final _more = find.byType(BandReportMenuButton);
final _sheet = find.byType(BandReportSheet);
final _field = find.descendant(of: _sheet, matching: find.byType(EditableText));

/// 프로필 조회를 세고, [hold]가 있으면 응답을 붙잡거나 [failure]로 실패시킨다.
class _Repository extends FakeBandProfileRepository {
  _Repository({super.profiles});

  int fetches = 0;
  Completer<BandProfile?>? hold;
  BandFailure? failure;

  @override
  Future<BandProfile?> fetchProfile(int bandId) {
    fetches++;
    if (failure case final failure?) return Future.error(failure);
    if (hold case final hold?) return hold.future;
    return super.fetchProfile(bandId);
  }
}

/// 저장소마다 새 ProviderScope를 만든다. 같은 저장소로 다시 그리면 같은 화면이 주소만 바뀐다.
Widget _app(_Repository repository, int? bandId, {VoidCallback? onEdit}) =>
    ProviderScope(
      key: ObjectKey(repository),
      overrides: [bandProfileRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandProfileView(
          bandId: bandId,
          onClose: () {},
          onEdit: onEdit,
          inquiryAction: (id) => SizedBox(key: ValueKey('inquiry_$id')),
          now: DateTime(2026, 12, 6),
        ),
      ),
    );

Future<ProviderContainer> _pump(
  WidgetTester tester,
  _Repository repository, {
  int? bandId = _other,
  VoidCallback? onEdit,
}) async {
  await tester.pumpWidget(_app(repository, bandId, onEdit: onEdit));
  await tester.pumpAndSettle();
  return ProviderScope.containerOf(
    tester.element(find.byType(BandProfileView)),
  );
}

/// ⋮ → 신고하기 → 기타를 고른다. [text]가 있으면 입력칸에 적는다.
Future<void> _openSheet(WidgetTester tester, {String? text}) async {
  await tester.tap(_more);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(BandReportMenuSheet.reportKey));
  await tester.pumpAndSettle();
  final etc = find.byKey(BandReportSheet.reasonKey(BandReportReason.etc));
  await tester.ensureVisible(etc);
  await tester.pumpAndSettle();
  await tester.tap(etc);
  await tester.pumpAndSettle();
  if (text == null) return;
  await tester.enterText(_field, text);
  await tester.pump();
}

String _detail(WidgetTester tester) =>
    tester.widget<EditableText>(_field).controller.text;

void main() {
  testWidgets('서버가 다른 팀(isMyBand false)으로 준 프로필에만 ⋮가 있고 문의 버튼은 그대로다', (
    tester,
  ) async {
    final repository = _Repository();
    await _pump(tester, repository);

    expect(_more, findsOneWidget);
    expect(find.byKey(const ValueKey('inquiry_$_other')), findsOneWidget);

    await _openSheet(tester, text: '보내지 않을 내용');
    final fetches = repository.fetches;
    final submit = find.byKey(BandReportSheet.submitKey);
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.pumpAndSettle();

    expect(_sheet, findsOneWidget);
    expect(_detail(tester), '보내지 않을 내용');
    expect(repository.fetches, fetches);
    expect(tester.takeException(), isNull);
  });

  testWidgets('내 밴드(팀원)에는 ⋮가 없고 프로필 수정 버튼은 그대로 동작한다', (tester) async {
    var edits = 0;
    void onEdit() => edits++;
    await _pump(tester, _Repository(), bandId: _mine, onEdit: onEdit);

    expect(_more, findsNothing);
    expect(find.byKey(const ValueKey('inquiry_$_mine')), findsNothing);
    await tester.tap(
      find.byWidgetPredicate((w) => w is AppButton && w.onPressed == onEdit),
    );
    expect(edits, 1);
  });

  testWidgets('읽는 중·오류·없는 밴드·주소 오류·다른 밴드 응답이면 신고 대상을 모르므로 ⋮가 없다', (
    tester,
  ) async {
    final loading = _Repository()..hold = Completer();
    await tester.pumpWidget(_app(loading, _other));
    await tester.pump();
    expect(_more, findsNothing, reason: '읽는 중');

    await _pump(
      tester,
      _Repository()..failure = const BandFailure(BandFailureReason.network),
    );
    expect(_more, findsNothing, reason: '오류');

    await _pump(tester, _Repository(), bandId: 404);
    expect(_more, findsNothing, reason: '없는 밴드');

    await _pump(tester, _Repository(), bandId: null);
    expect(_more, findsNothing, reason: '주소 오류');

    await _pump(
      tester,
      _Repository(profiles: {_other: _otherProfile.copyWith(bandId: 77)}),
    );
    expect(_more, findsNothing, reason: '다른 밴드 응답');
    expect(tester.takeException(), isNull);
  });

  testWidgets('계정이 바뀌어 프로필을 다시 읽는 동안 시트와 입력을 버리고, 내 밴드가 되면 ⋮를 숨긴다', (
    tester,
  ) async {
    final repository = _Repository();
    final container = await _pump(tester, repository);
    await _openSheet(tester, text: '이전 계정에서 적은 내용');

    final reload = repository.hold = Completer();
    // 라우터가 계정 전환 때 하는 것과 같다. 읽는 동안에는 스켈레톤이 계속 움직여 프레임만 넘긴다.
    container.invalidate(bandProfileProvider);
    await tester.pump();
    await tester.pump();
    expect(_sheet, findsNothing);
    expect(_field, findsNothing);
    expect(_more, findsNothing);

    reload.complete(_otherProfile.copyWith(isMyBand: true));
    await tester.pumpAndSettle();
    expect(_more, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('⋮ 메뉴를 연 채 프로필을 다시 읽으면 메뉴를 닫고 신고 시트를 열지 않는다', (tester) async {
    final repository = _Repository();
    final container = await _pump(tester, repository);
    final menu = find.byType(BandReportMenuSheet);

    // 바로 끝나는 다시 읽기: 같은 값이어도 새 응답이면 닫는다.
    await tester.tap(_more);
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
    container.invalidate(bandProfileProvider);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(_more, findsOneWidget);

    // 오래 걸리는 다시 읽기(계정 전환): 읽는 동안 ⋮도 없다.
    await tester.tap(_more);
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
    final reload = repository.hold = Completer();
    container.invalidate(bandProfileProvider);
    await tester.pump();
    await tester.pump();
    expect(menu, findsNothing);
    expect(_more, findsNothing);

    reload.complete(_otherProfile);
    await tester.pumpAndSettle();
    expect(_more, findsOneWidget);
    expect(menu, findsNothing);
    expect(_sheet, findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('다시 읽은 뒤에도 다른 팀이면 ⋮가 돌아오고 새로 연 시트는 빈 칸이다', (tester) async {
    final repository = _Repository();
    final container = await _pump(tester, repository);
    await _openSheet(tester, text: '다시 읽기 전 내용');

    container.invalidate(bandProfileProvider);
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_more, findsOneWidget);

    await _openSheet(tester);
    expect(_detail(tester), isEmpty);
  });

  testWidgets('주소의 밴드가 바뀌거나 화면을 떠나면 이전 밴드의 시트를 닫는다', (tester) async {
    final repository = _Repository(
      profiles: {
        ...FakeBandProfileRepository.devProfiles,
        9002: _otherProfile.copyWith(bandId: 9002),
      },
    );
    await _pump(tester, repository);
    await _openSheet(tester, text: '9001에 적은 내용');

    await tester.pumpWidget(_app(repository, 9002));
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(_more, findsOneWidget);

    await _openSheet(tester);
    expect(_detail(tester), isEmpty);
    await tester.enterText(_field, '9002에 적은 내용');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(_sheet, findsNothing);
    expect(tester.takeException(), isNull);
  });
}

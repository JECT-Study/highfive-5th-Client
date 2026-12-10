import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_profile_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_member_menu_sheet.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/app_dialog.dart';
import 'package:highfive/shared/widgets/app_notice.dart';
import 'package:highfive/shared/widgets/app_tag.dart';

/// 위임·내보내기를 [failure]로 실패시킨다.
class _FailingRepository extends FakeBandProfileRepository {
  _FailingRepository(this.failure);

  final BandFailureReason failure;
  int fetches = 0;

  @override
  Future<BandProfile?> fetchProfile(int bandId) {
    fetches++;
    return super.fetchProfile(bandId);
  }

  @override
  Future<BandProfile> delegateLeader(int bandId, int userId) async =>
      throw BandFailure(failure);
}

const _bandId = 3; // 새벽세시: 내가 대표자(김민지), 팀원 조하은·임선우·코코
const _target = '임선우';

Future<void> _pump(
  WidgetTester tester,
  FakeBandProfileRepository repository,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [bandProfileRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandProfileView(
          bandId: _bandId,
          onClose: () {},
          now: DateTime(2026, 12, 6),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _menu(String name) => find.byTooltip('$name 관리');

Future<void> _choose(WidgetTester tester, Key action) async {
  await tester.scrollUntilVisible(_menu(_target), 200);
  await tester.ensureVisible(_menu(_target));
  await tester.pumpAndSettle();
  await tester.tap(_menu(_target));
  await tester.pumpAndSettle();
  expect(find.byType(BandMemberMenuSheet), findsOneWidget);
  await tester.tap(find.byKey(action));
  await tester.pumpAndSettle();
}

Future<void> _tapDialog(WidgetTester tester, {required bool confirm}) async {
  final buttons = find.descendant(
    of: find.byType(AppDialog),
    matching: find.byType(AppButton),
  );
  await tester.tap(confirm ? buttons.last : buttons.first);
  await tester.pumpAndSettle();
}

bool _isLeader(WidgetTester tester, String name) {
  final row = find.ancestor(of: find.text(name), matching: find.byType(Row));
  return find
      .descendant(
        of: row.first,
        matching: find.byWidgetPredicate(
          (widget) => widget is AppTag && widget.label == '대표자',
        ),
      )
      .evaluate()
      .isNotEmpty;
}

void main() {
  testWidgets('대표자에게는 다른 팀원 줄에만 ⋯가 있고, 대표자가 아니면 없다', (tester) async {
    await _pump(tester, FakeBandProfileRepository());
    await tester.scrollUntilVisible(_menu(_target), 200);

    expect(_menu('조하은'), findsOneWidget);
    expect(_menu(_target), findsOneWidget);
    expect(_menu('김민지'), findsNothing);

    final notLeader = FakeBandProfileRepository(
      profiles: {
        _bandId: FakeBandProfileRepository.devProfiles[_bandId]!.copyWith(
          amLeader: false,
        ),
      },
    );
    await _pump(tester, notLeader);
    await tester.scrollUntilVisible(find.text(_target), 200);

    expect(find.byTooltip('$_target 관리'), findsNothing);
  });

  testWidgets('대표자로 변경하기 → 확인하면 그 팀원이 대표자가 되고 나는 ⋯를 잃는다', (tester) async {
    await _pump(tester, FakeBandProfileRepository());

    await _choose(tester, BandMemberMenuSheet.delegateKey);
    final dialog = tester.widget<AppDialog>(find.byType(AppDialog));
    expect(dialog.title, contains(_target));
    expect(dialog.destructive, isFalse);
    await _tapDialog(tester, confirm: true);

    expect(_isLeader(tester, _target), isTrue);
    expect(_isLeader(tester, '김민지'), isFalse);
    expect(find.byTooltip('조하은 관리'), findsNothing);
  });

  testWidgets('내보내기 → 확인하면 목록에서 빠진다', (tester) async {
    await _pump(tester, FakeBandProfileRepository());

    await _choose(tester, BandMemberMenuSheet.removeKey);
    expect(
      tester.widget<AppDialog>(find.byType(AppDialog)).destructive,
      isTrue,
    );
    await _tapDialog(tester, confirm: true);

    expect(find.text(_target), findsNothing);
    expect(find.text('조하은'), findsOneWidget);
  });

  testWidgets('확인 팝업에서 취소하면 아무것도 바뀌지 않는다', (tester) async {
    await _pump(tester, FakeBandProfileRepository());

    await _choose(tester, BandMemberMenuSheet.removeKey);
    await _tapDialog(tester, confirm: false);

    expect(find.text(_target), findsOneWidget);
    expect(_isLeader(tester, '김민지'), isTrue);
  });

  testWidgets('위임이 실패하면 안내하고, 서버 거절이면 프로필을 다시 읽는다', (tester) async {
    for (final (reason, refetch) in [
      (BandFailureReason.network, false),
      (BandFailureReason.unknown, true),
    ]) {
      final repository = _FailingRepository(reason);
      await _pump(tester, repository);
      final before = repository.fetches;

      await _choose(tester, BandMemberMenuSheet.delegateKey);
      await _tapDialog(tester, confirm: true);

      expect(find.byType(AppNotice), findsOneWidget, reason: reason.name);
      expect(repository.fetches > before, refetch, reason: reason.name);
      expect(_isLeader(tester, '김민지'), isTrue, reason: reason.name);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }
  });
}

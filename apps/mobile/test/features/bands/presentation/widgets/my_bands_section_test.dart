import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/widgets/my_bands_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_tag.dart';

/// 내 밴드 목록만 정해 둔 대로 돌려준다. [result]가 끝날 때까지 기다리게 할 수도 있다.
class _ScriptedRepository implements BandProfileRepository {
  _ScriptedRepository(this.result);

  Future<List<MyBand>> Function() result;
  int fetchCount = 0;

  @override
  Future<List<MyBand>> fetchMyBands() {
    fetchCount++;
    return result();
  }

  @override
  Future<BandProfile?> fetchProfile(int bandId) => throw UnimplementedError();

  @override
  Future<BandProfileForm?> fetchForm(int bandId) => throw UnimplementedError();

  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) =>
      throw UnimplementedError();
}

/// 화면을 띄우고 눌린 버튼 기록을 돌려받는다.
Future<List<String>> _pump(
  WidgetTester tester,
  _ScriptedRepository repository,
) async {
  final calls = <String>[];
  await tester.pumpWidget(
    ProviderScope(
      overrides: [bandProfileRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: MyBandsSection(
            onOpenBand: (id) => calls.add('open $id'),
            onCreateBand: () => calls.add('create'),
            onJoinBand: () => calls.add('join'),
          ),
        ),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('읽는 중이면 아무것도 그리지 않는다', (tester) async {
    final pending = Completer<List<MyBand>>();
    await _pump(tester, _ScriptedRepository(() => pending.future));
    await tester.pump();

    expect(find.byType(Text), findsNothing);
    expect(find.byKey(MyBandsSection.createButtonKey), findsNothing);
  });

  testWidgets('속한 밴드가 없으면 밴드 만들기·초대코드 입력하기를 보이고 누르면 알린다', (tester) async {
    final calls = await _pump(tester, _ScriptedRepository(() async => []));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(MyBandsSection.createButtonKey));
    await tester.tap(find.byKey(MyBandsSection.joinButtonKey));

    expect(calls, ['create', 'join']);
    expect(find.byType(AppTag), findsNothing);
  });

  testWidgets('읽지 못하면 다시 시도할 수 있다', (tester) async {
    final repository = _ScriptedRepository(
      () async => throw Exception('offline'),
    );
    await _pump(tester, repository);
    await tester.pumpAndSettle();

    repository.result = () async => [];
    await tester.tap(find.byType(TextButton));
    await tester.pumpAndSettle();

    expect(repository.fetchCount, 2);
    expect(find.byKey(MyBandsSection.createButtonKey), findsOneWidget);
  });

  testWidgets('속한 밴드를 늘어놓고 누르면 그 밴드를 연다', (tester) async {
    final calls = await _pump(
      tester,
      _ScriptedRepository(
        () async => [
          (bandId: 3, name: '새벽세시', profileImageUrl: null),
          (bandId: 4, name: '롹롹', profileImageUrl: null),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(AppTag), findsNWidgets(2));
    expect(find.byKey(MyBandsSection.createButtonKey), findsNothing);

    await tester.tap(find.byType(AppTag).last);

    expect(calls, ['open 4']);
  });
}

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/auth/data/repositories/profile_repository.dart';
import 'package:highfive/features/auth/data/services/profile_service.dart';
import 'package:highfive/features/auth/models/my_profile.dart';
import 'package:highfive/features/auth/models/profile_failure.dart';
import 'package:highfive/features/auth/presentation/providers/profile_providers.dart';
import 'package:highfive/features/auth/presentation/widgets/my_profile_section.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:highfive/shared/widgets/show/show_meta_text.dart';

const _profile = MyProfile(
  nickname: '하은',
  genres: ['록', '인디'],
  positions: ['베이스'],
);

/// 차례로 [results]를 돌려준다. [ProfileFailure]면 던지고, [Completer]면 끝날 때까지 기다린다.
class _FakeProfileRepository extends ProfileRepository {
  _FakeProfileRepository(this.results) : super(ProfileService(Dio()));

  final List<Object?> results;
  int fetchCount = 0;

  @override
  Future<MyProfile?> fetchMyProfile() async {
    final result = results[fetchCount++];
    return switch (result) {
      ProfileFailure() => throw result,
      Completer<MyProfile?>() => result.future,
      _ => result as MyProfile?,
    };
  }
}

Future<void> _pump(
  WidgetTester tester,
  _FakeProfileRepository repository, {
  VoidCallback? onEdit,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [profileRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: MyProfileSection(onEdit: onEdit)),
      ),
    ),
  );
  await tester.pump();
}

List<List<String>> _metaLines(WidgetTester tester) => [
  for (final line in tester.widgetList<ShowMetaText>(find.byType(ShowMetaText)))
    line.items,
];

void main() {
  testWidgets('닉네임 아래 장르 한 줄, 포지션 한 줄을 보이고 수정하기는 onEdit을 부른다', (tester) async {
    var edits = 0;
    await _pump(
      tester,
      _FakeProfileRepository([_profile]),
      onEdit: () => edits++,
    );

    expect(find.text('하은'), findsOneWidget);
    expect(_metaLines(tester), [
      ['록', '인디'],
      ['베이스'],
    ]);

    await tester.tap(find.byKey(MyProfileSection.editButtonKey));
    expect(edits, 1);
  });

  testWidgets('장르·포지션이 비면 그 줄을 그리지 않는다', (tester) async {
    await _pump(
      tester,
      _FakeProfileRepository([
        const MyProfile(nickname: '하은', genres: [], positions: ['보컬']),
      ]),
    );

    expect(_metaLines(tester), [
      ['보컬'],
    ]);
  });

  testWidgets('onEdit이 없으면 수정하기가 꺼진다', (tester) async {
    await _pump(tester, _FakeProfileRepository([_profile]));

    final button = tester.widget<AppButton>(
      find.byKey(MyProfileSection.editButtonKey),
    );
    expect(button.onPressed, isNull);
  });

  testWidgets('읽는 중에는 닉네임·버튼 없이 자리만 잡고, 받으면 보인다', (tester) async {
    final pending = Completer<MyProfile?>();
    await _pump(tester, _FakeProfileRepository([pending]));

    expect(find.byKey(MyProfileSection.editButtonKey), findsNothing);
    expect(find.text('하은'), findsNothing);

    pending.complete(_profile);
    await tester.pump();
    await tester.pump();

    expect(find.text('하은'), findsOneWidget);
  });

  testWidgets('못 읽으면 다시 시도를 보이고, 누르면 다시 읽는다', (tester) async {
    final repository = _FakeProfileRepository([
      const ProfileFailure(ProfileFailureReason.network, NetworkException()),
      _profile,
    ]);
    await _pump(tester, repository);

    expect(find.byKey(MyProfileSection.editButtonKey), findsNothing);

    await tester.tap(find.byKey(MyProfileSection.retryKey));
    await tester.pump();
    await tester.pump();

    expect(repository.fetchCount, 2);
    expect(find.text('하은'), findsOneWidget);
  });

  testWidgets('프로필이 없으면 아무것도 그리지 않는다', (tester) async {
    await _pump(tester, _FakeProfileRepository([null]));

    expect(find.byKey(MyProfileSection.editButtonKey), findsNothing);
    expect(find.byKey(MyProfileSection.retryKey), findsNothing);
    expect(find.byType(ShowMetaText), findsNothing);
  });
}

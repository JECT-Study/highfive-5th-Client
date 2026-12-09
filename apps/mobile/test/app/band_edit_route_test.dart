import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_edit_view.dart';
import 'package:highfive/shared/theme/app_theme.dart';

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  @override
  Future<BandOptions> fetchOptions() async => (
    genres: [(code: 'ROCK', label: '록')],
    positions: [(code: 'VOCAL', label: '보컬')],
    careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
    regions: [(code: 'SEOUL', label: '서울')],
  );

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async => [
    (code: 'ALL', label: '서울 전체'),
  ];
}

Future<void> _openProfile(WidgetTester tester) async {
  tester.view.physicalSize = const Size(375, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    initialLocation: AppRoutes.bandOf('3'),
    routes: [bandProfileRoute(usesChatFake: true), bandEditRoute()],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(
          FakeBandProfileRepository(
            forms: const {
              3: BandProfileForm(
                name: '새벽세시',
                genreCodes: ['ROCK'],
                positionCodes: ['VOCAL'],
                careerLevel: 'Y1_TO_3',
                regionCode: 'SEOUL',
                districtCodes: ['ALL'],
                introduction: '홍대 밴드',
              ),
            },
          ),
        ),
        bandRepositoryProvider.overrideWithValue(_FakeBandRepository()),
        bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
      ],
      child: MaterialApp.router(
        routerConfig: router,
        theme: AppTheme.appDefault,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('내 밴드의 프로필 수정하기는 수정 화면을 열고, 뒤로 가면 프로필로 돌아온다', (tester) async {
    await _openProfile(tester);

    await tester.tap(find.text('프로필 수정하기'));
    await tester.pumpAndSettle();
    expect(find.byType(BandEditView), findsOneWidget);

    await tester.tap(find.byTooltip('뒤로'));
    await tester.pumpAndSettle();
    expect(find.byType(BandEditView), findsNothing);
    expect(find.text('프로필 수정하기'), findsOneWidget);
  });

  testWidgets('저장하면 프로필로 돌아와 바뀐 소개를 다시 읽어 보인다', (tester) async {
    await _openProfile(tester);
    await tester.tap(find.text('프로필 수정하기'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(BandEditView.introductionFieldKey),
      '새로 쓴 소개',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();

    expect(find.byType(BandEditView), findsNothing);
    expect(find.text('새로 쓴 소개'), findsOneWidget);
  });
}

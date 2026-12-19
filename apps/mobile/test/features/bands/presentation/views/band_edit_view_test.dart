import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/views/band_edit_view.dart';
import 'package:highfive/features/bands/presentation/widgets/band_edit_sections.dart';
import 'package:highfive/features/bands/presentation/widgets/band_photo_picker.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../helpers/keyboard_layout.dart';

const _options = (
  genres: [(code: 'ROCK', label: '록'), (code: 'INDIE', label: '인디')],
  positions: [(code: 'VOCAL', label: '보컬'), (code: 'DRUM', label: '드럼')],
  careerLevels: [(code: 'Y1_TO_3', label: '1~3년')],
  regions: [(code: 'SEOUL', label: '서울')],
);

const _form = BandProfileForm(
  name: '새벽세시',
  genreCodes: ['ROCK'],
  positionCodes: ['VOCAL'],
  careerLevel: 'Y1_TO_3',
  regionCode: 'SEOUL',
  districtCodes: ['11440'],
  introduction: '홍대 밴드',
);

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  @override
  Future<BandOptions> fetchOptions() async => _options;

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async => [
    (code: 'ALL', label: '서울 전체'),
    (code: '11440', label: '마포구'),
  ];
}

class _FakePhotoPicker extends PhotoPicker {
  _FakePhotoPicker() : super(ImagePicker());

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => const PickedPhoto(
    path: '/tmp/new.jpg',
    sizeBytes: 1024,
    contentType: 'image/jpeg',
  );
}

class _FakeUploadRepository extends UploadRepository {
  _FakeUploadRepository() : super(UploadService(Dio(), Dio()));

  final purposes = <UploadPurpose>[];

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    purposes.add(purpose);
    return 'https://cdn.test/new.jpg';
  }
}

/// 화면을 띄우고 닫기·저장 콜백 기록을 돌려받는다.
Future<List<String>> _pump(
  WidgetTester tester, {
  FakeBandProfileRepository? profiles,
  _FakeUploadRepository? upload,
}) async {
  final calls = <String>[];
  // 입력칸이 모두 보이도록 화면을 길게 둔다.
  tester.view.physicalSize = const Size(375, 1800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(
          profiles ??
              FakeBandProfileRepository(
                profiles: const {
                  3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: true),
                },
                forms: const {3: _form},
              ),
        ),
        bandRepositoryProvider.overrideWithValue(_FakeBandRepository()),
        bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
        bandPhotoPickerProvider.overrideWithValue(_FakePhotoPicker()),
        bandUploadRepositoryProvider.overrideWithValue(
          upload ?? _FakeUploadRepository(),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandEditView(
          bandId: 3,
          onClose: () => calls.add('close'),
          onSaved: () => calls.add('saved'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

AppButton _save(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandEditView.saveButtonKey));

void main() {
  testWidgets('좁은 화면에서 키보드를 열어도 입력 중인 글자와 하단 버튼이 보인다', (tester) async {
    await _pump(tester);
    await tester.tap(find.byKey(BandSnsUrlsSection.addButtonKey));
    await checkKeyboardLayout(
      tester,
      fieldKey: BandSnsUrlsSection.fieldKey(0),
      actionKey: BandEditView.saveButtonKey,
      input: 'https://example.com/site',
    );
  });

  testWidgets('읽은 값으로 채우고 바뀐 것이 없으면 수정 완료가 꺼져 있다', (tester) async {
    await _pump(tester);

    expect(find.text('새벽세시'), findsOneWidget);
    expect(find.text('홍대 밴드'), findsOneWidget);
    expect(find.text('마포구'), findsOneWidget);
    expect(find.text('링크는 최대 3개까지 추가할 수 있어요.'), findsOneWidget);
    expect(find.text('0/10'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('소개를 고치고 수정 완료를 누르면 저장하고 닫는다', (tester) async {
    final calls = await _pump(tester);

    await tester.enterText(
      find.byKey(BandEditView.introductionFieldKey),
      '홍대 4인조 밴드',
    );
    await tester.pump();
    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();

    expect(calls, ['saved']);
  });

  testWidgets('사진 칸에서 앨범을 고르면 사진이 더해지고 BAND_PHOTO로 올린다', (tester) async {
    final upload = _FakeUploadRepository();
    await _pump(tester, upload: upload);

    await tester.tap(find.byKey(BandPhotosEditor.addTileKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(bandPhotoAlbumKey));
    await tester.pumpAndSettle();

    expect(find.text('1/10'), findsOneWidget);
    expect(find.byKey(BandPhotosEditor.removeKey(0)), findsOneWidget);

    await tester.tap(find.byKey(BandEditView.saveButtonKey));
    await tester.pumpAndSettle();
    expect(upload.purposes, [UploadPurpose.bandPhoto]);
  });

  testWidgets('링크 추가를 누르면 입력 줄이 생기고 http(s)가 아니면 안내한다', (tester) async {
    await _pump(tester);

    await tester.tap(find.byKey(BandSnsUrlsSection.addButtonKey));
    await tester.pump();
    await tester.enterText(
      find.byKey(BandSnsUrlsSection.fieldKey(0)),
      'instagram.com/dawn3',
    );
    await tester.pump();

    expect(find.text('http:// 또는 https://로 시작하는 주소를 넣어 주세요.'), findsOneWidget);
    expect(_save(tester).onPressed, isNull);
  });

  testWidgets('시스템 뒤로 가기는 상단 뒤로 버튼과 같이 닫는다', (tester) async {
    final calls = await _pump(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(calls, ['close']);
  });

  testWidgets('팀원이 아니면 수정할 수 없다고 보인다', (tester) async {
    await _pump(
      tester,
      profiles: FakeBandProfileRepository(
        profiles: const {
          3: BandProfile(bandId: 3, name: '새벽세시', isMyBand: false),
        },
      ),
    );

    expect(find.text('이 밴드의 프로필을 수정할 수 없어요.'), findsOneWidget);
  });
}

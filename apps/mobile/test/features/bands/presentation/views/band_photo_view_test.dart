import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_draft.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/created_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_create_view_model.dart';
import 'package:highfive/features/bands/presentation/views/band_photo_view.dart';
import 'package:highfive/shared/widgets/photo_source_sheet.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:highfive/shared/theme/app_theme.dart';
import 'package:highfive/shared/widgets/app_button.dart';
import 'package:image_picker/image_picker.dart';

const _band = (id: 12, name: '새벽세시', inviteCode: 'K7QX');

/// 생성은 [create]·[createError]대로 돌려준다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({this.create, this.createError})
    : super(BandService(Dio()));

  final Completer<CreatedBand>? create;
  final Object? createError;
  final created = <BandDraft>[];

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) async => [
    (code: 'ALL', label: '서울 전체'),
  ];

  @override
  Future<CreatedBand> createBand(BandDraft draft) {
    created.add(draft);
    if (createError case final error?) return Future.error(error);
    return create?.future ?? Future.value(_band);
  }
}

/// 사진 선택기 대신 [result]를 돌려준다.
class _FakePhotoPicker extends PhotoPicker {
  _FakePhotoPicker([this.result]) : super(ImagePicker());

  final PickedPhoto? result;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async => result;
}

/// 저장소 대신 정해진 주소를 돌려준다.
class _FakeUploadRepository extends UploadRepository {
  _FakeUploadRepository() : super(UploadService(Dio(), Dio()));

  static const fileUrl = 'https://cdn.test/bands/profile/a.jpg';

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async => fileUrl;
}

/// 두 정보 화면을 채운 뒤 사진 화면을 띄우고, 콜백 기록을 돌려받는다.
Future<List<Object>> _pump(
  WidgetTester tester,
  _FakeBandRepository repository, {
  bool filled = true,
  PickedPhoto? photo,
}) async {
  final calls = <Object>[];
  final container = ProviderContainer(
    overrides: [
      bandRepositoryProvider.overrideWithValue(repository),
      bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
      bandPhotoPickerProvider.overrideWithValue(_FakePhotoPicker(photo)),
      bandUploadRepositoryProvider.overrideWithValue(_FakeUploadRepository()),
    ],
  );
  addTearDown(container.dispose);
  container.listen(bandCreateViewModelProvider, (_, _) {});
  if (filled) {
    final viewModel = container.read(bandCreateViewModelProvider.notifier);
    viewModel
      ..changeName('새벽세시')
      ..toggleGenre('ROCK')
      ..selectCareerLevel('Y1_TO_3')
      ..togglePosition('VOCAL');
    await viewModel.selectRegion('SEOUL');
    viewModel
      ..toggleDistrict('ALL')
      ..changeIntroduction('홍대 인디 밴드');
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppTheme.light,
        home: BandPhotoView(
          onBack: () => calls.add('back'),
          onCreated: calls.add,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return calls;
}

AppButton _submit(WidgetTester tester) =>
    tester.widget<AppButton>(find.byKey(BandPhotoView.submitButtonKey));

void main() {
  testWidgets('밴드 이름을 보인다', (tester) async {
    await _pump(tester, _FakeBandRepository());

    expect(find.text('새벽세시'), findsOneWidget);
  });

  testWidgets('앨범에서 사진을 고르면 다음으로 바뀌고, 올린 주소로 만든다', (tester) async {
    final repository = _FakeBandRepository();
    await _pump(
      tester,
      repository,
      photo: const PickedPhoto(
        path: '/tmp/band.jpg',
        sizeBytes: 1024,
        contentType: 'image/jpeg',
      ),
    );

    String pickLabel() => tester
        .widget<Text>(
          find.descendant(
            of: find.byKey(BandPhotoView.pickButtonKey),
            matching: find.byType(Text),
          ),
        )
        .data!;
    final before = pickLabel();

    await tester.tap(find.byKey(BandPhotoView.pickButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(photoAlbumKey));
    await tester.pumpAndSettle();

    expect(_submit(tester).label, '다음');
    // 사진을 고른 뒤에는 고르기 링크가 다시 고르기로 바뀐다.
    expect(pickLabel(), isNot(before));

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pumpAndSettle();

    expect(
      repository.created.single.profileImageUrl,
      _FakeUploadRepository.fileUrl,
    );
  });

  testWidgets('10MB를 넘는 사진이면 안내하고 사진 없이 둔다', (tester) async {
    await _pump(
      tester,
      _FakeBandRepository(),
      photo: const PickedPhoto(
        path: '/tmp/band.jpg',
        sizeBytes: 11 * 1024 * 1024,
        contentType: 'image/jpeg',
      ),
    );

    await tester.tap(find.byKey(BandPhotoView.pickButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(photoAlbumKey));
    await tester.pumpAndSettle();

    expect(find.text('사진을 올릴 수 없어요'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(_submit(tester).label, '건너뛰기');
  });

  testWidgets('건너뛰기를 누르면 사진 없이 만들고, 방 코드 팝업을 닫으면 만든 밴드를 넘긴다', (tester) async {
    final repository = _FakeBandRepository();
    final calls = await _pump(tester, repository);

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pumpAndSettle();

    expect(repository.created.single.profileImageUrl, isNull);
    expect(find.text('K7QX'), findsOneWidget);
    expect(calls, isEmpty);

    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();

    expect(calls, [_band]);
  });

  testWidgets('만드는 중에는 로딩으로 보이고 다시 누를 수 없다', (tester) async {
    final create = Completer<CreatedBand>();
    final repository = _FakeBandRepository(create: create);
    await _pump(tester, repository);

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pump();

    expect(_submit(tester).loading, isTrue);
    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    expect(repository.created, hasLength(1));

    create.complete(_band);
    await tester.pumpAndSettle();
    await tester.tap(find.text('다음'));
    await tester.pumpAndSettle();
  });

  testWidgets('정보를 다 채우지 않았으면 건너뛰기를 누를 수 없다', (tester) async {
    await _pump(tester, _FakeBandRepository(), filled: false);

    expect(_submit(tester).onPressed, isNull);
  });

  testWidgets('연결 실패면 알리고 그대로 머물러 다시 누를 수 있다', (tester) async {
    final calls = await _pump(
      tester,
      _FakeBandRepository(
        createError: const BandFailure(BandFailureReason.network),
      ),
    );

    await tester.tap(find.byKey(BandPhotoView.submitButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();

    expect(calls, isEmpty);
    expect(_submit(tester).onPressed, isNotNull);
  });

  testWidgets('이전을 누르면 밴드 정보 2로 돌아간다', (tester) async {
    final calls = await _pump(tester, _FakeBandRepository());

    await tester.tap(find.text('이전'));

    expect(calls, ['back']);
  });
}

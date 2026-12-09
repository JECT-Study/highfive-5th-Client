import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/features/auth/models/photo_pick_problem.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_draft.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/band_rules.dart';
import 'package:highfive/features/bands/models/created_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_create_view_model.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_failure.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:image_picker/image_picker.dart';

const _band = (id: 12, name: '새벽세시', inviteCode: 'K7QX');
const _seoulDistricts = [
  (code: 'ALL', label: '전체'),
  (code: '11110', label: '종로구'),
  (code: '11440', label: '마포구'),
];
const _busanDistricts = [
  (code: 'ALL', label: '전체'),
  (code: '26350', label: '해운대구'),
];

class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({
    this.create,
    this.createError,
    this.deferDistricts = false,
  }) : super(BandService(Dio()));

  final Completer<CreatedBand>? create;
  final Object? createError;
  final created = <BandDraft>[];
  final bool deferDistricts;
  final districtRequests =
      <({String region, Completer<List<BandOption>> response})>[];

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) {
    final response = Completer<List<BandOption>>();
    districtRequests.add((region: regionCode, response: response));
    if (!deferDistricts) {
      response.complete(switch (regionCode) {
        'SEOUL' => _seoulDistricts,
        'BUSAN' => _busanDistricts,
        _ => throw StateError('예상하지 않은 시·도: $regionCode'),
      });
    }
    return response.future;
  }

  @override
  Future<CreatedBand> createBand(BandDraft draft) {
    created.add(draft);
    if (createError case final error?) return Future.error(error);
    return create?.future ?? Future.value(_band);
  }
}

/// 사진 선택기 대신 [result]를 돌려준다. [error]가 있으면 그것을 던진다.
class _FakePhotoPicker extends PhotoPicker {
  _FakePhotoPicker() : super(ImagePicker());

  PickedPhoto? result;
  Object? error;

  @override
  Future<PickedPhoto?> pick(PhotoSource source) async {
    if (error case final error?) throw error;
    return result;
  }
}

PickedPhoto _photo({
  int sizeBytes = 1024,
  String? contentType = 'image/jpeg',
}) => PickedPhoto(
  path: '/tmp/band.jpg',
  sizeBytes: sizeBytes,
  contentType: contentType,
);

/// 저장소 대신 [fileUrl]을 돌려주고 올린 용도를 기록한다. [error]가 있으면 실패한다.
class _FakeUploadRepository extends UploadRepository {
  _FakeUploadRepository() : super(UploadService(Dio(), Dio()));

  Object? error;
  final purposes = <UploadPurpose>[];

  static const fileUrl = 'https://cdn.test/bands/profile/a.jpg';

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    purposes.add(purpose);
    if (error case final error?) throw error;
    return fileUrl;
  }
}

ProviderContainer _container(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
  _FakePhotoPicker? picker,
  _FakeUploadRepository? upload,
]) {
  final container = ProviderContainer(
    overrides: [
      bandRepositoryProvider.overrideWithValue(repository),
      bandSessionExpiryProvider.overrideWithValue(expiry ?? SessionExpiry()),
      bandPhotoPickerProvider.overrideWithValue(picker ?? _FakePhotoPicker()),
      bandUploadRepositoryProvider.overrideWithValue(
        upload ?? _FakeUploadRepository(),
      ),
    ],
  );
  addTearDown(container.dispose);
  // autoDispose라 테스트 동안 구독해 둔다.
  container.listen(bandCreateViewModelProvider, (_, _) {});
  return container;
}

BandCreateState _state(ProviderContainer container) =>
    container.read(bandCreateViewModelProvider);

BandCreateViewModel _viewModel(ProviderContainer container) =>
    container.read(bandCreateViewModelProvider.notifier);

/// 밴드 정보 1을 채운 상태 (유효한 이름, 장르·연주 기간 선택).
ProviderContainer _basicsFilled(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
  _FakePhotoPicker? picker,
  _FakeUploadRepository? upload,
]) {
  final container = _container(repository, expiry, picker, upload);
  _viewModel(container)
    ..changeName('새벽세시')
    ..toggleGenre('ROCK')
    ..selectCareerLevel('Y1_TO_3');
  return container;
}

/// 두 정보 화면을 모두 채운 상태.
Future<ProviderContainer> _filled(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
  _FakePhotoPicker? picker,
  _FakeUploadRepository? upload,
]) async {
  final container = _basicsFilled(repository, expiry, picker, upload);
  final viewModel = _viewModel(container);
  await viewModel.selectRegion('SEOUL');
  viewModel
    ..togglePosition('VOCAL')
    ..toggleDistrict('11440')
    ..changeIntroduction('홍대 인디 밴드');
  return container;
}

void main() {
  group('이름 형식 검사 (입력이 멈추면)', () {
    const delay = BandCreateViewModel.nameValidationDelay;
    const tick = Duration(milliseconds: 1);

    test('입력이 멈춘 뒤에만 형식 오류를 표시한다', () {
      final container = _container(_FakeBandRepository());

      fakeAsync((async) {
        _viewModel(container).changeName('rock!');
        async.elapse(delay - tick);
        expect(_state(container).nameProblem, isNull);

        async.elapse(tick);
        expect(_state(container).nameProblem, BandNameProblem.invalidCharacter);
      });
    });

    test('입력 중에 다시 쓰면 기다리는 시간이 처음부터 다시 시작된다', () {
      final container = _container(_FakeBandRepository());

      fakeAsync((async) {
        _viewModel(container).changeName('rock');
        async.elapse(delay - tick);
        _viewModel(container).changeName('rock!');
        async.elapse(delay - tick);
        expect(_state(container).nameProblem, isNull);

        async.elapse(tick);
        expect(_state(container).nameProblem, BandNameProblem.invalidCharacter);
      });
    });

    test('한글·영문·숫자와 내부 공백을 허용한다', () {
      expect(validateBandName('  새벽  세시 Rock5  '), isNull);
      for (final name in ['rock!', 'ㅅ벽', '가\t나', '가\n나', '🎵']) {
        expect(
          validateBandName(name),
          BandNameProblem.invalidCharacter,
          reason: name,
        );
      }
    });

    test('앞뒤 공백을 제거한 이름이 1~20자여야 한다', () {
      expect(validateBandName(''), BandNameProblem.invalidLength);
      expect(validateBandName('   '), BandNameProblem.invalidLength);
      expect(validateBandName('가'), isNull);
      expect(validateBandName('  ${'가' * 20}  '), isNull);
      expect(validateBandName('가' * 21), BandNameProblem.invalidLength);
    });

    test('유효하지 않은 이름으로 바꾸면 즉시 진행을 막고 수정하면 다시 허용한다', () {
      final container = _basicsFilled(_FakeBandRepository());
      _viewModel(container).changeName('   ');
      expect(_state(container).canProceedBasics, isFalse);
      _viewModel(container).changeName('새벽 세시');
      expect(_state(container).canProceedBasics, isTrue);
    });
  });

  group('밴드 정보 1', () {
    test('장르 칩을 누르면 고른 순서대로 담고 다시 누르면 뺀다', () {
      final container = _container(_FakeBandRepository());

      _viewModel(container)
        ..toggleGenre('ROCK')
        ..toggleGenre('POP')
        ..toggleGenre('ROCK');

      expect(_state(container).genreCodes, ['POP']);
    });

    test('연주 기간은 하나만 고른다', () {
      final container = _container(_FakeBandRepository());

      _viewModel(container)
        ..selectCareerLevel('UNDER_1Y')
        ..selectCareerLevel('Y1_TO_3');

      expect(_state(container).careerLevel, 'Y1_TO_3');
    });

    test('이름·장르·연주 기간을 모두 채워야 다음으로 갈 수 있다', () {
      final container = _container(_FakeBandRepository());
      _viewModel(container)
        ..changeName('새벽세시')
        ..toggleGenre('ROCK');
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).selectCareerLevel('Y1_TO_3');

      expect(_state(container).canProceedBasics, isTrue);
    });

    test('장르 직접입력을 골랐으면 그 값이 1~10자 한글·영문·숫자여야 한다', () {
      final container = _basicsFilled(_FakeBandRepository());

      _viewModel(container).toggleGenre(BandDraft.genreCustomCode);
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).changeGenreCustomName('시티 팝');
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).changeGenreCustomName(' 시티팝 ');
      expect(_state(container).canProceedBasics, isTrue);
    });
  });

  group('밴드 정보 2', () {
    test('포지션·시도·시군구·소개를 모두 채워야 다음으로 갈 수 있다', () async {
      final container = _container(_FakeBandRepository());
      await _viewModel(container).selectRegion('SEOUL');
      _viewModel(container)
        ..togglePosition('VOCAL')
        ..toggleDistrict('11440');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changeIntroduction('   ');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changeIntroduction('홍대 인디 밴드');

      expect(_state(container).canProceedDetails, isTrue);
    });

    test('소개가 200자를 넘으면 다음으로 갈 수 없다', () async {
      final container = _container(_FakeBandRepository());
      await _viewModel(container).selectRegion('SEOUL');
      _viewModel(container)
        ..togglePosition('VOCAL')
        ..toggleDistrict('11440')
        ..changeIntroduction('가' * introductionMaxLength);
      expect(_state(container).canProceedDetails, isTrue);

      _viewModel(container)
          .changeIntroduction('가' * (introductionMaxLength + 1));

      expect(_state(container).canProceedDetails, isFalse);
    });

    test('포지션 직접입력을 골랐으면 그 값이 규칙에 맞아야 한다', () async {
      final container = _container(_FakeBandRepository());
      await _viewModel(container).selectRegion('SEOUL');
      _viewModel(container)
        ..togglePosition(BandDraft.positionCustomCode)
        ..toggleDistrict('11440')
        ..changeIntroduction('홍대 인디 밴드');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changePositionCustomName('하모니카');

      expect(_state(container).canProceedDetails, isTrue);
    });
  });

  group('시·군·구', () {
    test('조회에 실패하면 같은 시도로 재시도하고 작성 중인 소개와 포지션은 유지한다', () async {
      final repository = _FakeBandRepository(deferDistricts: true);
      final container = _basicsFilled(repository);
      final viewModel = _viewModel(container);
      final first = viewModel.selectRegion('SEOUL');
      expect(_state(container).districtOptions.isLoading, isTrue);
      viewModel
        ..togglePosition('VOCAL')
        ..changeIntroduction('홍대 인디 밴드')
        ..toggleDistrict('11440');
      expect(_state(container).districtCodes, isEmpty);

      repository.districtRequests.single.response.completeError(
        const BandFailure(BandFailureReason.network),
      );
      await first;
      expect(_state(container).districtOptions.hasError, isTrue);
      expect(_state(container).canCreate, isFalse);

      final retry = viewModel.retryDistricts();
      expect(_state(container).districtOptions.isLoading, isTrue);
      expect(repository.districtRequests.map((r) => r.region), [
        'SEOUL',
        'SEOUL',
      ]);
      repository.districtRequests.last.response.complete(_seoulDistricts);
      await retry;

      expect(_state(container).districtOptions.requireValue, _seoulDistricts);
      expect(_state(container).introduction, '홍대 인디 밴드');
      expect(_state(container).positionCodes, ['VOCAL']);
      expect(_state(container).canCreate, isFalse);
      viewModel.toggleDistrict('11440');
      expect(_state(container).canCreate, isTrue);
    });

    test('서버가 빈 목록을 주면 진행을 막고 재시도로 선택지를 다시 가져온다', () async {
      final repository = _FakeBandRepository(deferDistricts: true);
      final container = _basicsFilled(repository);
      final viewModel = _viewModel(container)
        ..togglePosition('VOCAL')
        ..changeIntroduction('홍대 인디 밴드');
      final first = viewModel.selectRegion('SEOUL');
      repository.districtRequests.single.response.complete([]);
      await first;
      viewModel.toggleDistrict('ALL');
      expect(_state(container).districtOptions.requireValue, isEmpty);
      expect(_state(container).canCreate, isFalse);

      final retry = viewModel.retryDistricts();
      expect(repository.districtRequests, hasLength(2));
      repository.districtRequests.last.response.complete(_seoulDistricts);
      await retry;
      viewModel.toggleDistrict('ALL');
      expect(_state(container).districtCodes, ['ALL']);
      expect(_state(container).canCreate, isTrue);
    });

    for (final staleFails in [false, true]) {
      test(
        '서울→부산→서울에서 첫 서울 조회의 늦은 ${staleFails ? '실패' : '성공'} 응답을 무시한다',
        () async {
          final repository = _FakeBandRepository(deferDistricts: true);
          final container = _container(repository);
          final viewModel = _viewModel(container);
          final firstSeoul = viewModel.selectRegion('SEOUL');
          final busan = viewModel.selectRegion('BUSAN');
          final lastSeoul = viewModel.selectRegion('SEOUL');
          final requests = repository.districtRequests;
          expect(requests.map((r) => r.region), ['SEOUL', 'BUSAN', 'SEOUL']);
          requests.last.response.complete(_seoulDistricts);
          await lastSeoul;
          viewModel.toggleDistrict('11440');

          if (staleFails) {
            requests.first.response.completeError(
              const BandFailure(BandFailureReason.network),
            );
          } else {
            requests.first.response.complete([_seoulDistricts.first]);
          }
          requests[1].response.complete(_busanDistricts);
          await Future.wait([firstSeoul, busan]);

          expect(_state(container).regionCode, 'SEOUL');
          expect(
            _state(container).districtOptions.requireValue,
            _seoulDistricts,
          );
          expect(_state(container).districtCodes, ['11440']);
        },
      );
    }

    test('같은 시도를 다시 고르면 선택을 유지하고 다른 시도에서는 새 목록의 구만 선택한다', () async {
      final repository = _FakeBandRepository(deferDistricts: true);
      final container = _container(repository);
      final viewModel = _viewModel(container);
      final seoul = viewModel.selectRegion('SEOUL');
      repository.districtRequests.single.response.complete(_seoulDistricts);
      await seoul;
      viewModel.toggleDistrict('11440');
      await viewModel.selectRegion('SEOUL');
      expect(repository.districtRequests, hasLength(1));
      expect(_state(container).districtCodes, ['11440']);

      final busan = viewModel.selectRegion('BUSAN');
      expect(_state(container).districtCodes, isEmpty);
      viewModel.toggleDistrict('11440');
      expect(_state(container).districtCodes, isEmpty);
      repository.districtRequests.last.response.complete(_busanDistricts);
      await busan;
      viewModel.toggleDistrict('11440');
      expect(_state(container).districtCodes, isEmpty);
      viewModel.toggleDistrict('26350');
      expect(_state(container).districtCodes, ['26350']);
    });

    test('전체와 개별 구는 함께 담지 않고 마지막 선택을 해제하면 진행을 막는다', () async {
      final container = await _filled(_FakeBandRepository());
      final viewModel = _viewModel(container);
      viewModel
        ..toggleDistrict('11110')
        ..toggleDistrict('ALL');
      expect(_state(container).districtCodes, ['ALL']);
      expect(_state(container).canProceedDetails, isTrue);
      viewModel.toggleDistrict('ALL');
      expect(_state(container).districtCodes, isEmpty);
      expect(_state(container).canProceedDetails, isFalse);
      viewModel
        ..toggleDistrict('ALL')
        ..toggleDistrict('11110');
      expect(_state(container).districtCodes, ['11110']);
      viewModel.toggleDistrict('11110');
      expect(_state(container).canProceedDetails, isFalse);
    });

    test('계정 교체 후 이전 시군구 응답이 새 세션에 반영되지 않는다', () async {
      var generation = 0;
      final repository = _FakeBandRepository(deferDistricts: true);
      final expiry = SessionExpiry(currentGeneration: () => generation);
      final container = _basicsFilled(repository, expiry);
      final request = _viewModel(container).selectRegion('SEOUL');
      generation++;
      repository.districtRequests.single.response.complete(_seoulDistricts);
      await request;
      expect(_state(container), const BandCreateState());
    });

    test('작성 화면의 상태가 폐기된 뒤 도착한 응답을 새 작성 화면에 적용하지 않는다', () async {
      final repository = _FakeBandRepository(deferDistricts: true);
      final container = _container(repository);
      final pending = _viewModel(container).selectRegion('SEOUL');
      container.invalidate(bandCreateViewModelProvider);
      expect(_state(container), const BandCreateState());
      repository.districtRequests.single.response.complete(_seoulDistricts);
      await pending;
      expect(_state(container), const BandCreateState());
    });
  });

  group('생성', () {
    test('다 채우지 않았으면 만들지 않는다', () async {
      final repository = _FakeBandRepository();
      final container = _basicsFilled(repository);

      await _viewModel(container).create();

      expect(repository.created, isEmpty);
    });

    test('선택한 시군구 순서대로 보내고 만든 밴드의 방 코드를 담는다', () async {
      final repository = _FakeBandRepository();
      final container = await _filled(repository);
      _viewModel(container).toggleDistrict('11110');

      await _viewModel(container).create();

      expect(
        repository.created.single,
        const BandDraft(
          name: '새벽세시',
          genreCodes: ['ROCK'],
          genreCustomName: '',
          positionCodes: ['VOCAL'],
          positionCustomName: '',
          careerLevel: 'Y1_TO_3',
          regionCode: 'SEOUL',
          districtCodes: ['11440', '11110'],
          introduction: '홍대 인디 밴드',
        ),
      );
      expect(_state(container).created, _band);
      expect(_state(container).creating, isFalse);
    });

    test('만드는 중에는 다시 눌러도 한 번만 보내고 입력도 바뀌지 않는다', () async {
      final create = Completer<CreatedBand>();
      final repository = _FakeBandRepository(create: create);
      final container = await _filled(repository);

      final first = _viewModel(container).create();
      expect(_state(container).creating, isTrue);
      unawaited(_viewModel(container).create());
      _viewModel(container)
        ..changeName('다른이름')
        ..toggleGenre('POP')
        ..toggleDistrict('ALL');
      await _viewModel(container).selectRegion('BUSAN');

      expect(repository.created, hasLength(1));
      expect(_state(container).name, '새벽세시');
      expect(_state(container).genreCodes, ['ROCK']);
      expect(_state(container).regionCode, 'SEOUL');
      expect(_state(container).districtCodes, ['11440']);
      expect(repository.districtRequests, hasLength(1));

      create.complete(_band);
      await first;
    });

    test('만든 뒤에는 다시 눌러도 또 만들지 않는다', () async {
      final repository = _FakeBandRepository();
      final container = await _filled(repository);

      await _viewModel(container).create();
      await _viewModel(container).create();

      expect(repository.created, hasLength(1));
    });

    test('회원이 없으면 세션을 끝내라고 알린다', () async {
      final expiry = SessionExpiry();
      final container = await _filled(
        _FakeBandRepository(
          createError: const BandFailure(BandFailureReason.userNotFound),
        ),
        expiry,
      );
      final notified = expectLater(expiry.stream, emits('USER_005'));

      await _viewModel(container).create();

      await notified;
    });

    test('계정 교체 뒤 도착한 회원 없음 응답은 새 세션을 만료시키지 않는다', () async {
      var generation = 0;
      final expiry = SessionExpiry(currentGeneration: () => generation);
      final expired = <String>[];
      final subscription = expiry.stream.listen(expired.add);
      addTearDown(subscription.cancel);
      final create = Completer<CreatedBand>();
      final container = await _filled(
        _FakeBandRepository(create: create),
        expiry,
      );

      final pending = _viewModel(container).create();
      generation++;
      create.completeError(const BandFailure(BandFailureReason.userNotFound));
      await pending;

      expect(expired, isEmpty);
      expect(_state(container), const BandCreateState());
    });

    test('연결 실패면 이유를 담고 다시 누를 수 있다', () async {
      final container = await _filled(
        _FakeBandRepository(
          createError: const BandFailure(BandFailureReason.network),
        ),
      );

      await _viewModel(container).create();

      expect(_state(container).failure, BandFailureReason.network);
      expect(_state(container).creating, isFalse);
      expect(_state(container).canCreate, isTrue);
    });
  });

  group('대표 사진', () {
    test('고른 사진을 BAND_PROFILE로 올리고 받은 주소로 만든다', () async {
      final repository = _FakeBandRepository();
      final picker = _FakePhotoPicker()..result = _photo();
      final upload = _FakeUploadRepository();
      final container = await _filled(repository, null, picker, upload);

      await _viewModel(container).pickPhoto(PhotoSource.album);
      expect(_state(container).photo?.path, '/tmp/band.jpg');
      await _viewModel(container).create();

      expect(upload.purposes, [UploadPurpose.bandProfile]);
      expect(
        repository.created.single.profileImageUrl,
        _FakeUploadRepository.fileUrl,
      );
      expect(_state(container).created, isNotNull);
    });

    test('사진 없이 만들면 올리지 않고 기본 이미지(null)로 만든다', () async {
      final repository = _FakeBandRepository();
      final upload = _FakeUploadRepository();
      final container = await _filled(repository, null, null, upload);

      await _viewModel(container).create();

      expect(upload.purposes, isEmpty);
      expect(repository.created.single.profileImageUrl, isNull);
    });

    test('10MB가 넘거나 받지 않는 형식이면 고르지 않고 이유를 담는다', () async {
      final picker = _FakePhotoPicker()
        ..result = _photo(sizeBytes: bandPhotoMaxBytes + 1);
      final container = _container(_FakeBandRepository(), null, picker);

      await _viewModel(container).pickPhoto(PhotoSource.album);
      expect(_state(container).photo, isNull);
      expect(_state(container).photoProblem, PhotoPickProblem.tooLarge);

      picker.result = _photo(contentType: null);
      await _viewModel(container).pickPhoto(PhotoSource.album);
      expect(_state(container).photo, isNull);
      expect(_state(container).photoProblem, PhotoPickProblem.unsupportedType);
    });

    test('권한을 거부하면 그 이유를 담고, 취소하면 이전 사진을 둔다', () async {
      final picker = _FakePhotoPicker()..result = _photo();
      final container = _container(_FakeBandRepository(), null, picker);
      await _viewModel(container).pickPhoto(PhotoSource.album);

      picker
        ..result = null
        ..error = const PhotoAccessDenied(PhotoSource.camera);
      await _viewModel(container).pickPhoto(PhotoSource.camera);
      expect(_state(container).photoProblem, PhotoPickProblem.cameraDenied);
      expect(_state(container).photo?.path, '/tmp/band.jpg');

      picker.error = null;
      await _viewModel(container).pickPhoto(PhotoSource.album);
      expect(_state(container).photoProblem, isNull);
      expect(_state(container).photo?.path, '/tmp/band.jpg');
    });

    test('업로드가 실패하면 만들지 않고, 다시 누르면 업로드부터 한다', () async {
      final repository = _FakeBandRepository();
      final picker = _FakePhotoPicker()..result = _photo();
      final upload = _FakeUploadRepository()
        ..error = const UploadFailure(UploadFailureReason.rejected);
      final container = await _filled(repository, null, picker, upload);
      await _viewModel(container).pickPhoto(PhotoSource.album);

      await _viewModel(container).create();
      expect(repository.created, isEmpty);
      expect(_state(container).failure, BandFailureReason.photoRejected);
      expect(_state(container).creating, isFalse);

      upload.error = null;
      await _viewModel(container).create();
      expect(upload.purposes, hasLength(2));
      expect(repository.created, hasLength(1));
    });

    test('올린 뒤 생성이 실패하면 다시 누를 때 같은 사진을 또 올리지 않는다', () async {
      final repository = _FakeBandRepository(
        createError: const BandFailure(BandFailureReason.network),
      );
      final picker = _FakePhotoPicker()..result = _photo();
      final upload = _FakeUploadRepository();
      final container = await _filled(repository, null, picker, upload);
      await _viewModel(container).pickPhoto(PhotoSource.album);

      await _viewModel(container).create();
      await _viewModel(container).create();

      expect(upload.purposes, hasLength(1));
      expect(repository.created, hasLength(2));
      expect(
        repository.created.last.profileImageUrl,
        _FakeUploadRepository.fileUrl,
      );
    });

    test('만드는 중에는 사진을 고를 수 없다', () async {
      final picker = _FakePhotoPicker()..result = _photo();
      final container = await _filled(
        _FakeBandRepository(create: Completer<CreatedBand>()),
        null,
        picker,
      );

      unawaited(_viewModel(container).create());
      await _viewModel(container).pickPhoto(PhotoSource.album);

      expect(_state(container).canPickPhoto, isFalse);
      expect(_state(container).photo, isNull);
    });
  });
}

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/core/sdk/photo_picker.dart';
import 'package:highfive/core/storage/secure_store.dart';
import 'package:highfive/features/auth/data/repositories/session_repository.dart';
import 'package:highfive/features/auth/models/session.dart';
import 'package:highfive/features/auth/models/photo_pick_problem.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_profile_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_options.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_edit_view_model.dart';
import 'package:highfive/features/uploads/data/repositories/upload_repository.dart';
import 'package:highfive/features/uploads/data/services/upload_service.dart';
import 'package:highfive/features/uploads/models/upload_failure.dart';
import 'package:highfive/features/uploads/models/upload_purpose.dart';
import 'package:image_picker/image_picker.dart';

const _form = BandProfileForm(
  name: '새벽세시',
  genreCodes: ['ROCK'],
  positionCodes: ['VOCAL'],
  careerLevel: 'Y1_TO_3',
  regionCode: 'SEOUL',
  districtCodes: ['11440'],
  introduction: '홍대 밴드',
  profileImageUrl: 'https://img.test/profile.jpg',
  snsUrls: ['https://instagram.com/dawn3'],
  photoUrls: ['https://img.test/1.jpg'],
  videoUrls: ['https://youtu.be/x'],
);

const _profile = BandProfile(bandId: 3, name: '새벽세시', isMyBand: true);

/// 시·군·구만 돌려준다. [deferDistricts]면 테스트가 응답을 끝낸다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({this.deferDistricts = false})
    : super(BandService(Dio()));

  final bool deferDistricts;
  final districtRequests =
      <({String region, Completer<List<BandOption>> response})>[];

  @override
  Future<List<BandOption>> fetchDistricts(String regionCode) {
    final response = Completer<List<BandOption>>();
    districtRequests.add((region: regionCode, response: response));
    if (!deferDistricts) {
      response.complete([
        (code: 'ALL', label: '전체'),
        (code: '11440', label: '마포구'),
        (code: '11410', label: '서대문구'),
      ]);
    }
    return response.future;
  }
}

/// 수정 화면 값·저장을 기록한다. [pendingSave]가 있으면 테스트가 저장 응답을 끝낸다.
class _ProfileRepository extends FakeBandProfileRepository {
  _ProfileRepository({this.form = _form, this.saveError})
    : super(profiles: const {3: _profile}, forms: {3: ?form});

  final BandProfileForm? form;
  final Object? saveError;
  Completer<bool>? pendingSave;
  final saves = <BandProfileForm>[];

  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) async {
    saves.add(form);
    if (saveError case final error?) throw error;
    if (pendingSave case final pending?) return pending.future;
    return super.updateProfile(bandId, form);
  }
}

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

PickedPhoto _photo(String path, {int sizeBytes = 1024}) =>
    PickedPhoto(path: path, sizeBytes: sizeBytes, contentType: 'image/jpeg');

/// 올린 파일을 기록하고 `https://cdn.test/{파일 이름}`을 돌려준다.
class _FakeUploadRepository extends UploadRepository {
  _FakeUploadRepository() : super(UploadService(Dio(), Dio()));

  /// 이 순번(1부터)의 업로드는 실패한다.
  final failingCalls = <int>{};
  Completer<String>? pendingUpload;
  final uploads = <({UploadPurpose purpose, String path})>[];

  @override
  Future<String> uploadImage({
    required UploadPurpose purpose,
    required String path,
    required int sizeBytes,
    required String contentType,
  }) async {
    uploads.add((purpose: purpose, path: path));
    if (pendingUpload case final pending?) return pending.future;
    if (failingCalls.contains(uploads.length)) {
      throw const UploadFailure(UploadFailureReason.unknown);
    }
    return 'https://cdn.test/${path.split('/').last}';
  }
}

class _Setup {
  _Setup({
    _ProfileRepository? profiles,
    _FakeBandRepository? bands,
    SessionExpiry? expiry,
  }) : profiles = profiles ?? _ProfileRepository(),
       bands = bands ?? _FakeBandRepository(),
       expiry = expiry ?? SessionExpiry() {
    container = ProviderContainer.test(
      overrides: [
        bandProfileRepositoryProvider.overrideWithValue(this.profiles),
        bandRepositoryProvider.overrideWithValue(this.bands),
        bandSessionExpiryProvider.overrideWithValue(this.expiry),
        bandPhotoPickerProvider.overrideWithValue(picker),
        bandUploadRepositoryProvider.overrideWithValue(upload),
      ],
    );
    subscription = container.listen(bandEditViewModelProvider(3), (_, _) {});
  }

  final _ProfileRepository profiles;
  final _FakeBandRepository bands;
  final SessionExpiry expiry;
  final picker = _FakePhotoPicker();
  final upload = _FakeUploadRepository();
  late final ProviderContainer container;
  late final ProviderSubscription<BandEditState> subscription;

  BandEditState get state => container.read(bandEditViewModelProvider(3));
  BandEditViewModel get viewModel =>
      container.read(bandEditViewModelProvider(3).notifier);
  int get revision => container.read(bandMembersRevisionProvider);

  /// 읽기와 시·군·구 응답을 기다린다.
  Future<void> loaded() async {
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
  }
}

void main() {
  test('실제 로그인 세대가 바뀌면 보관된 이전 초안의 입력과 첫 저장을 차단한다', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureStore(const FlutterSecureStorage());
    final sessions = SessionRepository(store);
    await sessions.save(const Session(accessToken: 'fixture-A'));
    final setup = _Setup(
      expiry: SessionExpiry(currentGeneration: () => store.sessionGeneration),
    );
    await setup.loaded();
    setup.viewModel.changeIntroduction('A의 저장 전 초안');
    final retained = setup.state.form;
    await sessions.save(const Session(accessToken: 'fixture-B'));

    setup.viewModel
      ..changeIntroduction('B에서 고친 값')
      ..changeSnsUrl(0, 'https://example.com/B')
      ..changeVideoUrl(0, 'https://youtu.be/B')
      ..removeVideoUrl(0)
      ..addVideoUrl();
    await setup.viewModel.save();

    expect(setup.state.form, retained);
    expect(setup.profiles.saves, isEmpty);
    expect(setup.upload.uploads, isEmpty);
    expect(setup.revision, 0);
  });

  test('이전 저장의 성공·실패 응답은 새 세대 초안의 저장과 잠금에 영향을 주지 않는다', () async {
    for (final fail in [false, true]) {
      FlutterSecureStorage.setMockInitialValues({});
      final store = SecureStore(const FlutterSecureStorage());
      final sessions = SessionRepository(store);
      final expiry = SessionExpiry(
        currentGeneration: () => store.sessionGeneration,
      );
      await sessions.save(const Session(accessToken: 'fixture-A'));
      final old = _Setup(expiry: expiry);
      await old.loaded();
      old.viewModel.changeIntroduction('A의 이전 초안');
      old.profiles.pendingSave = Completer<bool>();
      final oldSave = old.viewModel.save();

      await sessions.save(const Session(accessToken: 'fixture-B'));
      final fresh = _Setup(
        expiry: expiry,
        profiles: _ProfileRepository(
          form: _form.copyWith(introduction: 'B에서 다시 읽은 값'),
        ),
      );
      await fresh.loaded();
      fresh.viewModel.changeIntroduction('B의 새 초안');
      fresh.profiles.pendingSave = Completer<bool>();
      final freshSave = fresh.viewModel.save();
      if (fail) {
        old.profiles.pendingSave!.completeError(
          const BandFailure(BandFailureReason.network),
        );
      } else {
        old.profiles.pendingSave!.complete(true);
      }
      await oldSave;
      old.viewModel.changeIntroduction('B에서 이전 초안 수정 시도');
      await old.viewModel.save();

      expect(old.profiles.saves, hasLength(1));
      expect(old.state.form!.introduction, 'A의 이전 초안');
      expect(old.state.saved, isFalse);
      expect(old.revision, 0);
      expect(fresh.state.saving, isTrue);
      expect(fresh.state.form!.introduction, 'B의 새 초안');
      fresh.profiles.pendingSave!.complete(true);
      await freshSave;
      expect(fresh.state.saving, isFalse);
      expect(fresh.state.saved, isTrue);
      expect(fresh.profiles.saves.single.introduction, 'B의 새 초안');
      expect(fresh.revision, 1);
    }
  });

  test('같은 세대의 토큰 회전 뒤 저장 실패는 잠금을 풀고 같은 초안으로 재시도한다', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final store = SecureStore(const FlutterSecureStorage());
    final sessions = SessionRepository(store);
    await sessions.save(const Session(accessToken: 'fixture-A'));
    final generation = store.sessionGeneration;
    final setup = _Setup(
      expiry: SessionExpiry(currentGeneration: () => store.sessionGeneration),
    );
    await setup.loaded();
    setup.viewModel.changeIntroduction('같은 세대의 초안');
    setup.profiles.pendingSave = Completer<bool>();
    final saving = setup.viewModel.save();
    // AuthInterceptor의 재발급 저장처럼 replaceSession 없이 같은 저장 큐를 쓴다.
    await store.withSessionStorage(
      () => store.write(SecureStore.accessTokenKey, 'fixture-A-refreshed'),
    );
    expect(store.sessionGeneration, generation);
    setup.profiles.pendingSave!.completeError(
      const BandFailure(BandFailureReason.network),
    );
    await saving;

    expect(setup.state.saving, isFalse);
    expect(setup.state.locked, isFalse);
    expect(setup.state.canSave, isTrue);
    expect(setup.state.form!.introduction, '같은 세대의 초안');
    setup.profiles.pendingSave = Completer<bool>()..complete(true);
    await setup.viewModel.save();
    expect(setup.state.saving, isFalse);
    expect(setup.state.saved, isTrue);
    expect(setup.profiles.saves, hasLength(2));
  });

  test('빈 목록의 링크 추가 첫 탭은 두 빈 행을 만들고 한도까지 추가해도 변경이 아니다', () async {
    final setup = _Setup(
      profiles: _ProfileRepository(
        form: _form.copyWith(snsUrls: [], videoUrls: []),
      ),
    );
    await setup.loaded();
    setup.viewModel
      ..addSnsUrl()
      ..addVideoUrl();
    expect(setup.state.form!.snsUrls, ['', '']);
    expect(setup.state.form!.videoUrls, ['', '']);
    for (var i = 0; i < 5; i++) {
      setup.viewModel
        ..addSnsUrl()
        ..addVideoUrl();
    }
    expect(setup.state.form!.snsUrls, List.filled(3, ''));
    expect(setup.state.form!.videoUrls, List.filled(5, ''));
    expect(setup.state.hasChanges, isFalse);
    expect(setup.state.canSave, isFalse);
    await setup.viewModel.save();
    expect(setup.profiles.saves, isEmpty);
  });

  test('UTF-16 501자 기존 링크를 자르지 않고 500자로 직접 고치면 저장한다', () async {
    final boundary = 'https://example.com/${'😀' * 240}';
    expect(boundary.length, 500);
    final legacy = '${boundary}x';
    final setup = _Setup(
      profiles: _ProfileRepository(form: _form.copyWith(videoUrls: [legacy])),
    );
    await setup.loaded();
    setup.viewModel.changeIntroduction('소개만 수정');
    expect(setup.state.form!.videoUrls.single, legacy);
    await setup.viewModel.save();
    expect(setup.profiles.saves, isEmpty);
    setup.viewModel.changeVideoUrl(0, boundary);
    expect(setup.state.canSave, isTrue);
    await setup.viewModel.save();
    expect(setup.profiles.saves.single.videoUrls, [boundary]);
  });

  test('기존 초과·잘못된 링크를 보존하고 고친 뒤 저장 잠금과 실패 복구를 지킨다', () async {
    final longUrl = 'https://example.com/${'😀' * 241}';
    final legacy = _form.copyWith(
      snsUrls: [for (var i = 0; i < 4; i++) 'https://example.com/sns/$i'],
      videoUrls: [longUrl, for (var i = 1; i < 6; i++) 'https://youtu.be/$i'],
    );
    final setup = _Setup(profiles: _ProfileRepository(form: legacy));
    await setup.loaded();
    setup.viewModel.changeIntroduction('소개만 수정');
    expect(setup.state.form!.snsUrls, legacy.snsUrls);
    expect(setup.state.form!.videoUrls, legacy.videoUrls);
    expect(setup.state.canSave, isFalse);
    await setup.viewModel.save();
    expect(setup.profiles.saves, isEmpty);

    setup.viewModel
      ..removeSnsUrl(3)
      ..removeVideoUrl(5);
    expect(setup.state.canSave, isFalse);
    setup.viewModel.changeVideoUrl(0, 'https://youtu.be/corrected?t=42');
    expect(setup.state.canSave, isTrue);
    final corrected = setup.state.form!;
    setup.profiles.pendingSave = Completer<bool>();
    final saving = setup.viewModel.save();
    setup.viewModel
      ..removeVideoUrl(1)
      ..changeSnsUrl(0, 'https://example.com/ignored');
    expect(setup.state.locked, isTrue);
    expect(setup.state.form, corrected);
    setup.profiles.pendingSave!.completeError(
      const BandFailure(BandFailureReason.network),
    );
    await saving;
    expect(setup.state.failure, BandFailureReason.network);
    expect(setup.state.locked, isFalse);
    expect(setup.state.form, corrected);
    expect(setup.state.canSave, isTrue);
    setup.profiles.pendingSave = Completer<bool>()..complete(true);
    await setup.viewModel.save();
    expect(setup.profiles.saves, hasLength(2));
    expect(setup.profiles.saves.last.videoUrls, corrected.videoUrls);
    expect(setup.state.saved, isTrue);
  });

  test('기존 잘못된 링크는 소개만 고쳐도 저장되지 않고 수정하면 저장 가능하다', () async {
    for (final invalid in [
      'https://example.com/${'😀' * 241}',
      'https://example.com/a b',
      'https://example.com/a\u200bb',
      'https://example.com/a\u0000b',
      'ftp://example.com/video',
      'https:///video',
    ]) {
      for (final video in [false, true]) {
        final legacy = video
            ? _form.copyWith(videoUrls: [invalid])
            : _form.copyWith(snsUrls: [invalid]);
        final setup = _Setup(profiles: _ProfileRepository(form: legacy));
        await setup.loaded();
        setup.viewModel.changeIntroduction('소개만 수정');
        expect(setup.state.form!.snsUrls, legacy.snsUrls);
        expect(setup.state.form!.videoUrls, legacy.videoUrls);
        await setup.viewModel.save();
        expect(setup.profiles.saves, isEmpty, reason: invalid);
        if (video) {
          setup.viewModel.changeVideoUrl(0, 'https://youtu.be/corrected');
        } else {
          setup.viewModel.changeSnsUrl(0, 'https://example.com/corrected');
        }
        expect(setup.state.canSave, isTrue);
      }
    }
  });

  test('영상 5줄과 SNS 3줄 제한은 독립이고 가운데 삭제 후 순서대로 저장한다', () async {
    final setup = _Setup();
    await setup.loaded();
    final vm = setup.viewModel;
    for (var i = 0; i < 6; i++) {
      vm.addVideoUrl();
      vm.addSnsUrl();
    }
    expect(setup.state.form!.videoUrls, hasLength(5));
    expect(setup.state.form!.snsUrls, hasLength(3));
    expect(setup.state.canAddVideoUrl, isFalse);
    expect(setup.state.canAddSnsUrl, isFalse);
    vm
      ..changeVideoUrl(0, ' https://youtube.com/watch?v=edited&t=99 ')
      ..changeVideoUrl(1, 'https://youtu.be/middle')
      ..changeVideoUrl(2, 'https://youtu.be/last')
      ..removeVideoUrl(1)
      ..changeSnsUrl(1, ' https://example.com/contact ');
    expect(setup.state.canAddVideoUrl, isTrue);
    expect(setup.state.canAddSnsUrl, isFalse);
    await vm.save();
    final saved = setup.profiles.saves.single;
    expect(saved.videoUrls, [
      'https://youtube.com/watch?v=edited&t=99',
      'https://youtu.be/last',
    ]);
    expect(saved.snsUrls, [
      'https://instagram.com/dawn3',
      'https://example.com/contact',
    ]);
    expect(saved.profileImageUrl, _form.profileImageUrl);
    expect(saved.photoUrls, _form.photoUrls);
    expect(await setup.profiles.fetchForm(3), saved);
  });

  test('영상만 있는 밴드에서 소개를 저장해도 쿼리와 순서가 유지된다', () async {
    final videos = [
      'https://youtube.com/watch?v=first&list=live&t=42',
      'https://youtu.be/second?si=a%2Bb',
    ];
    final setup = _Setup(
      profiles: _ProfileRepository(
        form: _form.copyWith(snsUrls: [], photoUrls: [], videoUrls: videos),
      ),
    );
    await setup.loaded();
    setup.viewModel
      ..addVideoUrl()
      ..changeIntroduction('새 소개');
    await setup.viewModel.save();
    final saved = setup.profiles.saves.single;
    expect(saved.videoUrls, videos);
    expect(saved.photoUrls, isEmpty);
    expect(saved.snsUrls, isEmpty);
  });

  test('빈 영상 줄은 변경이 아니며 모든 SNS·영상을 지울 수 있다', () async {
    final setup = _Setup();
    await setup.loaded();
    setup.viewModel.addVideoUrl();
    expect(setup.state.hasChanges, isFalse);
    setup.viewModel
      ..removeVideoUrl(1)
      ..removeVideoUrl(0)
      ..removeSnsUrl(0);
    expect(setup.state.canSave, isTrue);
    await setup.viewModel.save();
    expect(setup.profiles.saves.single.videoUrls, isEmpty);
    expect(setup.profiles.saves.single.snsUrls, isEmpty);
    expect(setup.profiles.saves.single.photoUrls, _form.photoUrls);
  });

  test('잘못된 영상 주소는 저장 호출을 막는다', () async {
    final setup = _Setup();
    await setup.loaded();
    setup.viewModel.changeVideoUrl(0, 'https://example.com/a\u2028b');
    await setup.viewModel.save();
    expect(setup.profiles.saves, isEmpty);
    expect(setup.state.canSave, isFalse);
  });

  test('저장 중에는 영상 추가·변경·삭제를 무시한다', () async {
    final setup = _Setup();
    await setup.loaded();
    setup.viewModel.changeVideoUrl(0, 'https://youtu.be/edited');
    setup.profiles.pendingSave = Completer<bool>();
    final saving = setup.viewModel.save();
    setup.viewModel
      ..addVideoUrl()
      ..changeVideoUrl(0, 'https://youtu.be/other')
      ..removeVideoUrl(0);
    expect(setup.state.form!.videoUrls, ['https://youtu.be/edited']);
    expect(setup.state.canAddVideoUrl, isFalse);
    setup.profiles.pendingSave!.complete(true);
    await saving;
  });

  test('사진 업로드 중 계정이 바뀌면 이전 계정의 프로필을 저장하지 않는다', () async {
    var generation = 0;
    final setup = _Setup(
      expiry: SessionExpiry(currentGeneration: () => generation),
    );
    await setup.loaded();
    setup.picker.result = _photo('/tmp/cover.jpg');
    await setup.viewModel.pickProfilePhoto(PhotoSource.album);
    setup.upload.pendingUpload = Completer<String>();
    final saving = setup.viewModel.save();
    generation++;
    setup.upload.pendingUpload!.complete('https://cdn.test/cover.jpg');
    await saving;
    setup.viewModel.changeVideoUrl(0, 'https://youtu.be/other');
    expect(setup.profiles.saves, isEmpty);
    expect(setup.state.form!.videoUrls, _form.videoUrls);
    expect(setup.revision, 0);
  });

  test('SNS와 영상은 각각 안전한 주소·길이·개수로 검증한다', () {
    for (final invalid in [
      'javascript:alert(1)',
      'file:///tmp/video',
      'https:///watch',
      'https://example.com/a b',
      'https://example.com/a\u2003b',
      'https://example.com/a\u0085b',
      'https://example.com/a\u0000b',
      'https://example.com/${'a' * 481}',
    ]) {
      for (final form in [
        _form.copyWith(snsUrls: [invalid]),
        _form.copyWith(videoUrls: [invalid]),
      ]) {
        expect(BandEditState(form: form).valid, isFalse, reason: invalid);
      }
    }
    expect(
      BandEditState(
        form: _form.copyWith(
          snsUrls: List.filled(4, 'https://example.com/sns'),
        ),
      ).valid,
      isFalse,
    );
    expect(
      BandEditState(
        form: _form.copyWith(
          videoUrls: List.filled(6, 'https://example.com/video'),
        ),
      ).valid,
      isFalse,
    );
    expect(
      BandEditState(
        form: _form.copyWith(
          videoUrls: [' https://www.youtube.com/watch?v=x&t=42 ', '  '],
        ),
      ).valid,
      isTrue,
    );
  });

  test('읽은 값과 사진·시·군·구로 채우고, 바뀐 것이 없으면 저장할 수 없다', () async {
    final setup = _Setup();
    await setup.loaded();

    final state = setup.state;
    expect(state.status, BandEditStatus.ready);
    expect(state.form, _form);
    expect(state.photos, [const BandEditPhoto.saved('https://img.test/1.jpg')]);
    expect(state.districtOptions.value, hasLength(3));
    expect(state.valid, isTrue);
    expect(state.canSave, isFalse);
  });

  test('팀원이 아니면 고칠 수 없다', () async {
    final setup = _Setup(profiles: _ProfileRepository(form: null));
    await setup.loaded();

    expect(setup.state.status, BandEditStatus.notEditable);
    setup.viewModel
      ..addVideoUrl()
      ..changeVideoUrl(0, 'https://youtu.be/not-a-member')
      ..removeVideoUrl(0);
    await setup.viewModel.save();
    expect(setup.profiles.saves, isEmpty);
  });

  test('공백만 바꾸면 바뀐 것이 아니고, 소개를 고치면 저장할 수 있다', () async {
    final setup = _Setup();
    await setup.loaded();

    setup.viewModel.changeIntroduction(' 홍대 밴드 ');
    expect(setup.state.canSave, isFalse);

    setup.viewModel.changeIntroduction('홍대 4인조 밴드');
    expect(setup.state.canSave, isTrue);
  });

  test('필수 값이 비거나 SNS 주소가 http(s)가 아니면 저장할 수 없다', () async {
    final setup = _Setup();
    await setup.loaded();
    final viewModel = setup.viewModel;

    viewModel.changeIntroduction('  ');
    expect(setup.state.canSave, isFalse);
    viewModel
      ..changeIntroduction('새 소개')
      ..toggleGenre('ROCK');
    expect(setup.state.canSave, isFalse);
    viewModel
      ..toggleGenre('ROCK')
      ..changeSnsUrl(0, 'instagram.com/dawn3');
    expect(setup.state.canSave, isFalse);
    viewModel.changeSnsUrl(0, 'https://instagram.com/dawn3');
    expect(setup.state.canSave, isTrue);
  });

  test('SNS 링크는 최대 3줄이고 빈 줄은 저장할 때 뺀다', () async {
    final setup = _Setup();
    await setup.loaded();
    final viewModel = setup.viewModel
      ..addSnsUrl()
      ..addSnsUrl()
      ..addSnsUrl();

    expect(setup.state.form!.snsUrls, hasLength(BandProfileForm.snsUrlMax));
    expect(setup.state.canAddSnsUrl, isFalse);

    viewModel
      ..changeSnsUrl(1, 'https://youtube.com/@dawn3')
      ..removeSnsUrl(0);
    expect(setup.state.form!.snsUrls, ['https://youtube.com/@dawn3', '']);
  });

  test('시·도를 바꾸면 고른 구를 비우고 새 목록에서 다시 고르게 한다', () async {
    final setup = _Setup();
    await setup.loaded();

    await setup.viewModel.selectRegion('BUSAN');
    expect(setup.state.form!.districtCodes, isEmpty);
    expect(setup.state.canSave, isFalse);
    expect(setup.bands.districtRequests.last.region, 'BUSAN');

    setup.viewModel.toggleDistrict('ALL');
    expect(setup.state.form!.districtCodes, ['ALL']);
    setup.viewModel.toggleDistrict('11440');
    expect(setup.state.form!.districtCodes, ['11440']);
    expect(setup.state.canSave, isTrue);
  });

  test('늦게 온 이전 시·도의 시·군·구 응답은 버린다', () async {
    final bands = _FakeBandRepository(deferDistricts: true);
    final setup = _Setup(bands: bands);
    await setup.loaded();

    final busan = setup.viewModel.selectRegion('BUSAN');
    bands.districtRequests.first.response.complete([
      (code: '11440', label: '마포구'),
    ]);
    await Future<void>.delayed(Duration.zero);
    expect(setup.state.districtOptions.isLoading, isTrue);

    bands.districtRequests.last.response.complete([
      (code: '26350', label: '해운대구'),
    ]);
    await busan;
    expect(setup.state.districtOptions.value!.single.code, '26350');
  });

  group('사진', () {
    test('사진 칸은 최대 10장이고 ✕로 지운다', () async {
      final setup = _Setup();
      await setup.loaded();
      for (var i = 0; i < 10; i++) {
        setup.picker.result = _photo('/tmp/$i.jpg');
        await setup.viewModel.addPhoto(PhotoSource.album);
      }

      expect(setup.state.photos, hasLength(BandProfileForm.photoMax));
      expect(setup.state.canAddPhoto, isFalse);

      setup.viewModel.removePhoto(0);
      expect(setup.state.photos, hasLength(9));
      expect(setup.state.photos.first, isA<PickedBandEditPhoto>());
    });

    test('사진을 지우기만 해도 바뀐 것이다', () async {
      final setup = _Setup();
      await setup.loaded();

      setup.viewModel.removePhoto(0);

      expect(setup.state.canSave, isTrue);
    });

    test('10MB가 넘으면 더하지 않고 이유를 담는다', () async {
      final setup = _Setup();
      await setup.loaded();
      setup.picker.result = _photo('/tmp/big.jpg', sizeBytes: 11 << 20);

      await setup.viewModel.addPhoto(PhotoSource.album);

      expect(setup.state.photos, hasLength(1));
      expect(setup.state.photoProblem, PhotoPickProblem.tooLarge);
    });

    test(
      '저장하면 새 대표 사진은 BAND_PROFILE, 새 사진은 BAND_PHOTO로 올리고 순서대로 보낸다',
      () async {
        final setup = _Setup();
        await setup.loaded();
        setup.picker.result = _photo('/tmp/profile.jpg');
        await setup.viewModel.pickProfilePhoto(PhotoSource.camera);
        setup.picker.result = _photo('/tmp/new.jpg');
        await setup.viewModel.addPhoto(PhotoSource.album);

        await setup.viewModel.save();

        expect(setup.upload.uploads, [
          (purpose: UploadPurpose.bandProfile, path: '/tmp/profile.jpg'),
          (purpose: UploadPurpose.bandPhoto, path: '/tmp/new.jpg'),
        ]);
        final saved = setup.profiles.saves.single;
        expect(saved.profileImageUrl, 'https://cdn.test/profile.jpg');
        expect(saved.photoUrls, [
          'https://img.test/1.jpg',
          'https://cdn.test/new.jpg',
        ]);
        // 화면에 없는 영상도 지워지지 않게 그대로 보낸다.
        expect(saved.videoUrls, ['https://youtu.be/x']);
        expect(setup.state.saved, isTrue);
      },
    );

    test('업로드가 실패하면 저장하지 않고, 다시 누르면 올린 사진은 또 올리지 않는다', () async {
      final setup = _Setup();
      await setup.loaded();
      setup.picker.result = _photo('/tmp/profile.jpg');
      await setup.viewModel.pickProfilePhoto(PhotoSource.album);
      setup.picker.result = _photo('/tmp/new.jpg');
      await setup.viewModel.addPhoto(PhotoSource.album);

      // 대표 사진은 올라갔고 사진 칸에서 실패한다.
      setup.upload.failingCalls.add(2);
      await setup.viewModel.save();

      expect(setup.upload.uploads, hasLength(2));
      expect(setup.profiles.saves, isEmpty);
      expect(setup.state.failure, BandFailureReason.photoUploadFailed);
      expect(setup.state.saving, isFalse);

      await setup.viewModel.save();
      expect(setup.upload.uploads.map((u) => u.path), [
        '/tmp/profile.jpg',
        '/tmp/new.jpg',
        '/tmp/new.jpg',
      ]);
      expect(setup.profiles.saves, hasLength(1));
    });
  });

  group('저장', () {
    test('저장 중에는 두 번 눌러도 한 번만 보내고 입력도 바뀌지 않는다', () async {
      final setup = _Setup();
      await setup.loaded();
      setup.profiles.pendingSave = Completer<bool>();
      setup.viewModel.changeIntroduction('새 소개');

      final first = setup.viewModel.save();
      await setup.viewModel.save();
      setup.viewModel.changeIntroduction('또 고침');

      expect(setup.profiles.saves, hasLength(1));
      expect(setup.state.form!.introduction, '새 소개');

      setup.profiles.pendingSave!.complete(true);
      await first;
      expect(setup.state.saved, isTrue);
    });

    test('성공하면 프로필·내 밴드 목록을 다시 읽게 하고, 화면을 먼저 닫아도 알린다', () async {
      final setup = _Setup();
      await setup.loaded();
      setup.profiles.pendingSave = Completer<bool>();
      setup.viewModel.changeIntroduction('새 소개');

      final saving = setup.viewModel.save();
      setup.subscription.close();
      await Future<void>.delayed(Duration.zero);
      setup.profiles.pendingSave!.complete(true);
      await saving;

      expect(setup.revision, 1);
    });

    test('그사이 팀원이 아니게 되면(false) 고칠 수 없음으로 바꾼다', () async {
      final setup = _Setup();
      await setup.loaded();
      setup.profiles.pendingSave = Completer<bool>()..complete(false);
      setup.viewModel.changeIntroduction('새 소개');

      await setup.viewModel.save();

      expect(setup.state.status, BandEditStatus.notEditable);
      expect(setup.revision, 0);
    });

    test('실패하면 이유를 담고 입력을 두어 다시 누를 수 있다', () async {
      final setup = _Setup(
        profiles: _ProfileRepository(
          saveError: const BandFailure(BandFailureReason.network),
        ),
      );
      await setup.loaded();
      setup.viewModel.changeIntroduction('새 소개');

      await setup.viewModel.save();

      expect(setup.state.failure, BandFailureReason.network);
      expect(setup.state.canSave, isTrue);
      expect(setup.state.form!.introduction, '새 소개');
    });

    test('회원이 없으면 세션을 끝내라고 알린다', () async {
      final expiry = SessionExpiry();
      final expired = <String>[];
      final subscription = expiry.stream.listen(expired.add);
      addTearDown(subscription.cancel);
      final setup = _Setup(
        expiry: expiry,
        profiles: _ProfileRepository(
          saveError: const BandFailure(BandFailureReason.userNotFound),
        ),
      );
      await setup.loaded();
      setup.viewModel.changeIntroduction('새 소개');

      await setup.viewModel.save();

      expect(expired, ['USER_005']);
    });

    test('계정이 바뀐 뒤 도착한 저장 응답은 버린다', () async {
      var generation = 0;
      final setup = _Setup(
        expiry: SessionExpiry(currentGeneration: () => generation),
      );
      await setup.loaded();
      setup.profiles.pendingSave = Completer<bool>();
      setup.viewModel.changeIntroduction('새 소개');

      final saving = setup.viewModel.save();
      generation++;
      setup.profiles.pendingSave!.complete(true);
      await saving;

      expect(setup.revision, 0);
      expect(setup.state.saved, isFalse);
    });
  });
}

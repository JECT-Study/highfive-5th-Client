import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_profile_repository.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_name_check_result.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_edit_view_model.dart';

const _bandId = 4;

const _form = BandProfileForm(
  name: '롹롹',
  genreCodes: ['ROCK'],
  positionCodes: ['BASS', 'CUSTOM'],
  positionCustomName: '꽹과리',
  careerLevel: 'Y1_TO_3',
  regionCode: 'SEOUL',
  introduction: '홍대 밴드예요.',
  snsUrls: ['https://a.example', 'https://b.example'],
);

/// 서버 대신 수정 값을 주고 저장 요청을 기록한다.
/// [save]가 있으면 저장 응답 시점을 테스트가 정한다.
class _FakeProfileRepository implements BandProfileRepository {
  _FakeProfileRepository({this.save});

  BandProfileForm? form = _form;
  final Completer<bool>? save;

  /// 있으면 읽기가 이것으로 실패한다.
  Object? fetchError;

  /// 있으면 저장이 이것으로 실패한다.
  Object? saveError;
  final saved = <BandProfileForm>[];

  @override
  Future<BandProfileForm?> fetchForm(int bandId) {
    if (fetchError case final error?) return Future.error(error);
    return Future.value(form);
  }

  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) {
    saved.add(form);
    if (saveError case final error?) return Future.error(error);
    return save?.future ?? Future.value(true);
  }

  @override
  Future<BandProfile?> fetchProfile(int bandId) async => null;

  @override
  Future<List<MyBand>> fetchMyBands() async => const [];
}

/// 이름 확인만 쓴다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository() : super(BandService(Dio()));

  BandNameCheckResult result = BandNameCheckResult.available;
  final checked = <String>[];

  @override
  Future<BandNameCheckResult> checkName(String name) async {
    checked.add(name);
    return result;
  }
}

final _provider = bandEditViewModelProvider(_bandId);

ProviderContainer _container(
  _FakeProfileRepository profiles, [
  _FakeBandRepository? bands,
]) {
  final container = ProviderContainer(
    overrides: [
      bandProfileRepositoryProvider.overrideWithValue(profiles),
      bandRepositoryProvider.overrideWithValue(bands ?? _FakeBandRepository()),
      bandSessionExpiryProvider.overrideWithValue(SessionExpiry()),
    ],
  );
  addTearDown(container.dispose);
  // autoDispose라 테스트 동안 구독해 둔다.
  container.listen(_provider, (_, _) {});
  return container;
}

BandEditState _state(ProviderContainer container) => container.read(_provider);

BandEditViewModel _viewModel(ProviderContainer container) =>
    container.read(_provider.notifier);

/// 읽기가 끝날 때까지 기다린다.
Future<void> _loaded(ProviderContainer container) async {
  final done = Completer<void>();
  final subscription = container.listen(_provider, (_, next) {
    if (next.status != BandEditStatus.loading && !done.isCompleted) {
      done.complete();
    }
  }, fireImmediately: true);
  await done.future;
  subscription.close();
}

Future<ProviderContainer> _ready(
  _FakeProfileRepository profiles, [
  _FakeBandRepository? bands,
]) async {
  final container = _container(profiles, bands);
  await _loaded(container);
  return container;
}

void main() {
  group('읽기', () {
    test('현재 값을 채우고, 바꾼 것이 없으면 저장할 수 없다', () async {
      final container = await _ready(_FakeProfileRepository());

      expect(_state(container).status, BandEditStatus.ready);
      expect(_state(container).form, _form);
      expect(_state(container).positionCustomSelected, isTrue);
      expect(_state(container).canSave, isFalse);
    });

    test('없는 밴드이거나 팀원이 아니면 고칠 수 없다', () async {
      final container = await _ready(_FakeProfileRepository()..form = null);

      expect(_state(container).status, BandEditStatus.notEditable);
      expect(_state(container).locked, isTrue);
    });

    test('읽기에 실패하면 다시 시도할 수 있다', () async {
      final profiles = _FakeProfileRepository()
        ..fetchError = const BandFailure(BandFailureReason.network);
      final container = await _ready(profiles);
      expect(_state(container).status, BandEditStatus.loadFailed);

      profiles.fetchError = null;
      await _viewModel(container).retryLoad();

      expect(_state(container).status, BandEditStatus.ready);
      expect(_state(container).form, _form);
    });
  });

  group('이름', () {
    test('이름을 안 바꾸면 중복 확인 없이 저장한다', () async {
      final bands = _FakeBandRepository();
      final profiles = _FakeProfileRepository();
      final container = await _ready(profiles, bands);

      _viewModel(container).changeIntroduction('새 소개예요.');
      expect(_state(container).canSave, isTrue);
      await _viewModel(container).save();

      expect(bands.checked, isEmpty);
      expect(profiles.saved.single.introduction, '새 소개예요.');
      expect(_state(container).saved, isTrue);
    });

    test('이름을 바꾸면 중복 확인을 통과해야 저장할 수 있다', () async {
      final bands = _FakeBandRepository();
      final container = await _ready(_FakeProfileRepository(), bands);

      _viewModel(container).changeName('새벽세시');
      expect(_state(container).canSave, isFalse);
      expect(_state(container).canCheckName, isTrue);

      await _viewModel(container).checkName();

      expect(bands.checked, ['새벽세시']);
      expect(_state(container).canSave, isTrue);
    });

    test('원래 이름으로 돌아오면 확인하지 않아도 된다', () async {
      final container = await _ready(_FakeProfileRepository());

      _viewModel(container)
        ..changeName('새벽세시')
        ..changeName('롹롹');

      expect(_state(container).nameChanged, isFalse);
      expect(_state(container).nameOk, isTrue);
      expect(_state(container).canCheckName, isFalse);
    });

    test('저장 때 이름이 이미 쓰이면 다시 확인하게 하고 입력은 남긴다', () async {
      final profiles = _FakeProfileRepository()
        ..saveError = const BandFailure(BandFailureReason.nameTaken);
      final container = await _ready(profiles);
      _viewModel(container).changeName('새벽세시');
      await _viewModel(container).checkName();

      await _viewModel(container).save();

      expect(_state(container).failure, BandFailureReason.nameTaken);
      expect(_state(container).nameCheck, BandNameCheckResult.duplicated);
      expect(_state(container).form?.name, '새벽세시');
      expect(_state(container).canSave, isFalse);
    });
  });

  group('저장', () {
    test('두 번 눌러도 한 번만 보낸다', () async {
      final save = Completer<bool>();
      final profiles = _FakeProfileRepository(save: save);
      final container = await _ready(profiles);
      _viewModel(container).changeIntroduction('새 소개예요.');

      final first = _viewModel(container).save();
      final second = _viewModel(container).save();
      expect(_state(container).saving, isTrue);
      save.complete(true);
      await Future.wait([first, second]);

      expect(profiles.saved, hasLength(1));
      expect(_state(container).saved, isTrue);
    });

    test('그사이 팀원이 아니게 됐으면 고칠 수 없다로 바뀐다', () async {
      final container = await _ready(
        _FakeProfileRepository(save: Completer<bool>()..complete(false)),
      );
      _viewModel(container).changeIntroduction('새 소개예요.');

      await _viewModel(container).save();

      expect(_state(container).saved, isFalse);
      expect(_state(container).status, BandEditStatus.notEditable);
    });

    test('연결 실패는 입력을 남기고 다시 누를 수 있다', () async {
      final profiles = _FakeProfileRepository()
        ..saveError = const BandFailure(BandFailureReason.network);
      final container = await _ready(profiles);
      _viewModel(container).changeIntroduction('새 소개예요.');

      await _viewModel(container).save();

      expect(_state(container).failure, BandFailureReason.network);
      expect(_state(container).form?.introduction, '새 소개예요.');
      expect(_state(container).canSave, isTrue);
    });

    test('빈 SNS 줄·고르지 않은 직접입력·앞뒤 공백은 빼고 보낸다', () async {
      final profiles = _FakeProfileRepository();
      final container = await _ready(profiles);
      _viewModel(container)
        ..togglePosition('CUSTOM')
        ..changeIntroduction('  새 소개예요.  ')
        ..addSnsUrl();

      await _viewModel(container).save();

      final sent = profiles.saved.single;
      expect(sent.positionCodes, ['BASS']);
      expect(sent.positionCustomName, isNull);
      expect(sent.introduction, '새 소개예요.');
      expect(sent.snsUrls, _form.snsUrls);
    });

    test('빈 줄만 더하면 바뀐 것이 없다', () async {
      final container = await _ready(_FakeProfileRepository());

      _viewModel(container).addSnsUrl();

      expect(_state(container).hasChanges, isFalse);
      expect(_state(container).canSave, isFalse);
    });

    test('규칙에 맞지 않으면 저장할 수 없다', () async {
      final container = await _ready(_FakeProfileRepository());

      _viewModel(container).changeSnsUrl(0, 'instagram.com/abc');
      expect(_state(container).canSave, isFalse);

      _viewModel(container)
        ..changeSnsUrl(0, 'https://a.example')
        ..changeIntroduction('   ');
      expect(_state(container).canSave, isFalse);

      _viewModel(container)
        ..changeIntroduction('새 소개예요.')
        ..changePositionCustomName('');
      expect(_state(container).canSave, isFalse);
    });
  });

  group('SNS 링크', () {
    test('지운 주소는 되돌리면 원래 자리로 돌아온다', () async {
      final container = await _ready(_FakeProfileRepository());

      _viewModel(container).removeSnsUrl(0);
      expect(_state(container).form?.snsUrls, ['https://b.example']);
      expect(_state(container).removedSnsUrl?.url, 'https://a.example');

      _viewModel(container).undoRemoveSnsUrl();

      expect(_state(container).form?.snsUrls, _form.snsUrls);
      expect(_state(container).removedSnsUrl, isNull);
    });

    test('빈 줄을 지우면 되돌릴 것이 없다', () async {
      final container = await _ready(_FakeProfileRepository());

      _viewModel(container)
        ..addSnsUrl()
        ..removeSnsUrl(2);

      expect(_state(container).form?.snsUrls, _form.snsUrls);
      expect(_state(container).removedSnsUrl, isNull);
    });

    test('최대 개수면 더하지 않는다', () async {
      final container = await _ready(_FakeProfileRepository());

      for (var i = 0; i < BandProfileForm.snsUrlMax + 2; i++) {
        _viewModel(container).addSnsUrl();
      }

      expect(
        _state(container).form?.snsUrls,
        hasLength(BandProfileForm.snsUrlMax),
      );
      expect(_state(container).canAddSnsUrl, isFalse);
    });
  });
}

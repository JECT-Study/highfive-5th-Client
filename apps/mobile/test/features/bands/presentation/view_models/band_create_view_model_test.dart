import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_repository.dart';
import 'package:highfive/features/bands/data/services/band_service.dart';
import 'package:highfive/features/bands/models/band_draft.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_name_check_result.dart';
import 'package:highfive/features/bands/models/band_rules.dart';
import 'package:highfive/features/bands/models/created_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_create_view_model.dart';

const _band = (id: 12, name: '새벽세시', inviteCode: 'K7QX');

/// 서버 대신 확인·생성 결과를 돌려주고 받은 요청을 기록한다.
/// [check]·[create]가 있으면 응답 시점을 테스트가 정하고, [createError]가 있으면 생성이 실패한다.
class _FakeBandRepository extends BandRepository {
  _FakeBandRepository({this.check, this.create, this.createError})
    : super(BandService(Dio()));

  final Completer<BandNameCheckResult>? check;
  final Completer<CreatedBand>? create;
  final Object? createError;

  /// 있으면 이름 확인이 이것으로 실패한다.
  Object? checkError;
  final checked = <String>[];
  final created = <BandDraft>[];

  @override
  Future<BandNameCheckResult> checkName(String name) {
    checked.add(name);
    if (checkError case final error?) return Future.error(error);
    return check?.future ?? Future.value(BandNameCheckResult.available);
  }

  @override
  Future<CreatedBand> createBand(BandDraft draft) {
    created.add(draft);
    if (createError case final error?) return Future.error(error);
    return create?.future ?? Future.value(_band);
  }
}

ProviderContainer _container(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
]) {
  final container = ProviderContainer(
    overrides: [
      bandRepositoryProvider.overrideWithValue(repository),
      bandSessionExpiryProvider.overrideWithValue(expiry ?? SessionExpiry()),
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

/// 밴드 정보 1을 채운 상태 (이름 확인 통과, 장르·연주 기간 선택).
Future<ProviderContainer> _basicsFilled(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
]) async {
  final container = _container(repository, expiry);
  _viewModel(container)
    ..changeName('새벽세시')
    ..toggleGenre('ROCK')
    ..selectCareerLevel('Y1_TO_3');
  await _viewModel(container).checkName();
  return container;
}

/// 두 정보 화면을 모두 채운 상태.
Future<ProviderContainer> _filled(
  _FakeBandRepository repository, [
  SessionExpiry? expiry,
]) async {
  final container = await _basicsFilled(repository, expiry);
  _viewModel(container)
    ..togglePosition('VOCAL')
    ..selectRegion('SEOUL')
    ..changeIntroduction('홍대 인디 밴드');
  return container;
}

void main() {
  group('이름 형식 검사 (입력이 멈추면)', () {
    const delay = BandCreateViewModel.nameValidationDelay;
    const tick = Duration(milliseconds: 1);

    test('입력이 멈춘 뒤에만 안내하고, 서버에는 묻지 않는다', () {
      final repository = _FakeBandRepository();
      final container = _container(repository);

      fakeAsync((async) {
        _viewModel(container).changeName('rock!');
        async.elapse(delay - tick);
        expect(_state(container).nameCheck, isNull);

        async.elapse(tick);
        expect(
          _state(container).nameCheck,
          BandNameCheckResult.invalidCharacter,
        );
        expect(repository.checked, isEmpty);
      });
    });

    test('입력 중에 다시 쓰면 기다리는 시간이 처음부터 다시 시작된다', () {
      final container = _container(_FakeBandRepository());

      fakeAsync((async) {
        _viewModel(container).changeName('rock');
        async.elapse(delay - tick);
        _viewModel(container).changeName('rock!');
        async.elapse(delay - tick);
        expect(_state(container).nameCheck, isNull);

        async.elapse(tick);
        expect(
          _state(container).nameCheck,
          BandNameCheckResult.invalidCharacter,
        );
      });
    });

    test('공백·특수문자·조합이 끝나지 않은 자음·모음은 글자 오류다', () {
      for (final name in ['새벽 세시', 'rock!', 'ㅅ벽']) {
        expect(
          validateBandName(name),
          BandNameCheckResult.invalidCharacter,
          reason: name,
        );
      }
    });

    test('1~10자면 길이가 맞고, 11자부터 길이 오류다', () {
      expect(validateBandName('a'), isNull);
      expect(validateBandName('a' * bandNameMaxLength), isNull);
      expect(
        validateBandName('a' * (bandNameMaxLength + 1)),
        BandNameCheckResult.invalidLength,
      );
    });
  });

  group('중복 확인 (버튼)', () {
    test('형식이 틀리면 누를 수 없고 서버에 묻지 않는다', () async {
      final repository = _FakeBandRepository();
      final container = _container(repository);
      _viewModel(container).changeName('rock!');

      expect(_state(container).canCheckName, isFalse);
      await _viewModel(container).checkName();

      expect(repository.checked, isEmpty);
    });

    test('누르면 서버에 묻고 결과를 담는다', () async {
      final repository = _FakeBandRepository();
      final container = _container(repository);
      _viewModel(container).changeName('새벽세시');

      await _viewModel(container).checkName();

      expect(repository.checked, ['새벽세시']);
      expect(_state(container).nameAvailable, isTrue);
      expect(_state(container).canCheckName, isFalse);
    });

    test('확인하지 못하면 이유를 따로 담고, 다시 누를 수 있다', () async {
      final repository = _FakeBandRepository()
        ..checkError = const BandFailure(BandFailureReason.network);
      final container = _container(repository);
      _viewModel(container).changeName('새벽세시');

      await _viewModel(container).checkName();

      expect(_state(container).nameCheckFailure, BandFailureReason.network);
      expect(_state(container).failure, isNull);
      expect(_state(container).canCheckName, isTrue);
    });

    test('확인을 통과한 뒤 이름을 고치면 다시 확인해야 한다', () async {
      final container = await _basicsFilled(_FakeBandRepository());
      expect(_state(container).canProceedBasics, isTrue);

      _viewModel(container).changeName('새벽네시');

      expect(_state(container).nameCheck, isNull);
      expect(_state(container).canProceedBasics, isFalse);
    });

    test('확인하는 사이 이름을 고치면 늦게 온 결과는 버린다', () async {
      final check = Completer<BandNameCheckResult>();
      final container = _container(_FakeBandRepository(check: check));
      _viewModel(container).changeName('새벽세시');

      final pending = _viewModel(container).checkName();
      _viewModel(container).changeName('새벽네시');
      check.complete(BandNameCheckResult.available);
      await pending;

      expect(_state(container).name, '새벽네시');
      expect(_state(container).nameCheck, isNull);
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

    test('팀원 수는 2에서 시작해 2~20 밖으로 나가지 않는다', () {
      final container = _container(_FakeBandRepository());
      expect(_state(container).memberCount, memberCountMin);
      expect(_state(container).canDecreaseMemberCount, isFalse);

      _viewModel(container).decreaseMemberCount();
      expect(_state(container).memberCount, memberCountMin);

      for (var i = 0; i < memberCountMax + 5; i++) {
        _viewModel(container).increaseMemberCount();
      }
      expect(_state(container).memberCount, memberCountMax);
      expect(_state(container).canIncreaseMemberCount, isFalse);
    });

    test('이름 확인·장르·연주 기간을 모두 채워야 다음으로 갈 수 있다', () async {
      final container = _container(_FakeBandRepository());
      _viewModel(container)
        ..changeName('새벽세시')
        ..toggleGenre('ROCK');
      await _viewModel(container).checkName();
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).selectCareerLevel('Y1_TO_3');

      expect(_state(container).canProceedBasics, isTrue);
    });

    test('장르 직접입력을 골랐으면 그 값이 1~10자 한글·영문·숫자여야 한다', () async {
      final container = await _basicsFilled(_FakeBandRepository());

      _viewModel(container).toggleGenre(BandDraft.genreCustomCode);
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).changeGenreCustomName('시티 팝');
      expect(_state(container).canProceedBasics, isFalse);

      _viewModel(container).changeGenreCustomName(' 시티팝 ');
      expect(_state(container).canProceedBasics, isTrue);
    });
  });

  group('밴드 정보 2', () {
    test('포지션·지역·소개를 모두 채워야 다음으로 갈 수 있다', () {
      final container = _container(_FakeBandRepository());
      _viewModel(container)
        ..togglePosition('VOCAL')
        ..selectRegion('SEOUL');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changeIntroduction('   ');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changeIntroduction('홍대 인디 밴드');

      expect(_state(container).canProceedDetails, isTrue);
    });

    test('소개가 200자를 넘으면 다음으로 갈 수 없다', () {
      final container = _container(_FakeBandRepository());
      _viewModel(container)
        ..togglePosition('VOCAL')
        ..selectRegion('SEOUL')
        ..changeIntroduction('가' * introductionMaxLength);
      expect(_state(container).canProceedDetails, isTrue);

      _viewModel(container)
          .changeIntroduction('가' * (introductionMaxLength + 1));

      expect(_state(container).canProceedDetails, isFalse);
    });

    test('포지션 직접입력을 골랐으면 그 값이 규칙에 맞아야 한다', () {
      final container = _container(_FakeBandRepository());
      _viewModel(container)
        ..togglePosition(BandDraft.positionCustomCode)
        ..selectRegion('SEOUL')
        ..changeIntroduction('홍대 인디 밴드');
      expect(_state(container).canProceedDetails, isFalse);

      _viewModel(container).changePositionCustomName('하모니카');

      expect(_state(container).canProceedDetails, isTrue);
    });
  });

  group('생성', () {
    test('다 채우지 않았으면 만들지 않는다', () async {
      final repository = _FakeBandRepository();
      final container = await _basicsFilled(repository);

      await _viewModel(container).create();

      expect(repository.created, isEmpty);
    });

    test('입력을 그대로 보내고, 만든 밴드(방 코드)를 담는다', () async {
      final repository = _FakeBandRepository();
      final container = await _filled(repository);
      _viewModel(container)
        ..increaseMemberCount()
        ..changeIntroduction('홍대 인디 밴드');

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
          memberCount: 3,
          regionCode: 'SEOUL',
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
        ..selectRegion('BUSAN');

      expect(repository.created, hasLength(1));
      expect(_state(container).name, '새벽세시');
      expect(_state(container).genreCodes, ['ROCK']);
      expect(_state(container).regionCode, 'SEOUL');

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

    test('그 사이 다른 밴드가 이름을 가져갔으면 중복으로 되돌린다', () async {
      final container = await _filled(
        _FakeBandRepository(
          createError: const BandFailure(BandFailureReason.nameTaken),
        ),
      );

      await _viewModel(container).create();

      expect(_state(container).failure, BandFailureReason.nameTaken);
      expect(_state(container).nameCheck, BandNameCheckResult.duplicated);
      expect(_state(container).canProceedBasics, isFalse);
      expect(_state(container).creating, isFalse);
      expect(_state(container).created, isNull);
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
}

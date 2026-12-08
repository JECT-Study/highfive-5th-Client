import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_preview.dart';
import 'package:highfive/features/bands/models/joined_band.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_join_view_model.dart';

const JoinedBand _band = (id: 12, name: '소음공장');

/// 서버 대신 합류 결과를 돌려주고 받은 코드를 기록한다.
/// [joinCompleter]가 있으면 응답 시점을 테스트가 정하고, [joinError]가 있으면 실패한다.
class _FakeBandJoinRepository implements BandJoinRepository {
  _FakeBandJoinRepository({this.joinCompleter});

  final Completer<JoinedBand>? joinCompleter;
  Object? joinError;
  final joined = <String>[];

  // 확인 시트 흐름은 ViewModel을 연결할 때 채운다.
  @override
  Future<BandPreview> preview(String inviteCode) => throw UnimplementedError();

  @override
  Future<JoinedBand> join(String inviteCode) {
    joined.add(inviteCode);
    if (joinError case final error?) return Future.error(error);
    return joinCompleter?.future ?? Future.value(_band);
  }
}

ProviderContainer _container(
  _FakeBandJoinRepository repository, [
  SessionExpiry? expiry,
]) {
  final container = ProviderContainer(
    overrides: [
      bandJoinRepositoryProvider.overrideWithValue(repository),
      bandSessionExpiryProvider.overrideWithValue(expiry ?? SessionExpiry()),
    ],
  );
  addTearDown(container.dispose);
  // autoDispose라 테스트 동안 구독해 둔다.
  container.listen(bandJoinViewModelProvider, (_, _) {});
  return container;
}

BandJoinState _state(ProviderContainer container) =>
    container.read(bandJoinViewModelProvider);

BandJoinViewModel _viewModel(ProviderContainer container) =>
    container.read(bandJoinViewModelProvider.notifier);

/// 코드를 넣고 "다음"을 눌러 확인 시트가 열린 상태.
ProviderContainer _confirming(
  _FakeBandJoinRepository repository, [
  SessionExpiry? expiry,
]) {
  final container = _container(repository, expiry);
  _viewModel(container)
    ..changeCode('k7qx')
    ..confirmCode();
  return container;
}

void main() {
  group('코드 입력', () {
    test('대문자로 바꾸고 영문·숫자만 4자리까지 담는다', () {
      final container = _container(_FakeBandJoinRepository());

      _viewModel(container).changeCode('k7-q x9');

      expect(_state(container).code, 'K7QX');
    });

    test('4자리가 되기 전에는 시트를 열 수 없다', () {
      final container = _container(_FakeBandJoinRepository());

      _viewModel(container).changeCode('K7Q');
      expect(_state(container).canConfirm, isFalse);
      _viewModel(container).confirmCode();

      expect(_state(container).confirming, isFalse);
      _viewModel(container).changeCode('K7QX');
      expect(_state(container).canConfirm, isTrue);
    });
  });

  group('시트', () {
    test('다음은 서버에 묻지 않고 시트를 열고 입력을 잠근다', () {
      final repository = _FakeBandJoinRepository();
      final container = _confirming(repository);

      expect(_state(container).confirming, isTrue);
      expect(repository.joined, isEmpty);
      expect(_state(container).locked, isTrue);
      _viewModel(container).changeCode('AAAA');
      expect(_state(container).code, 'K7QX');
    });

    test('다시 입력하기는 시트를 닫고 코드는 남긴다', () {
      final container = _confirming(_FakeBandJoinRepository());

      _viewModel(container).cancelConfirm();

      expect(_state(container).confirming, isFalse);
      expect(_state(container).code, 'K7QX');
      expect(_state(container).locked, isFalse);
    });
  });

  group('합류', () {
    test('합류하면 서버가 준 밴드를 joined에 담는다', () async {
      final repository = _FakeBandJoinRepository();
      final container = _confirming(repository);

      await _viewModel(container).join();

      expect(repository.joined, ['K7QX']);
      expect(_state(container).joined, _band);
      expect(_state(container).joining, isFalse);
    });

    test('시트가 열리지 않았으면 합류하지 않는다', () async {
      final repository = _FakeBandJoinRepository();
      final container = _container(repository);
      _viewModel(container).changeCode('K7QX');

      await _viewModel(container).join();

      expect(repository.joined, isEmpty);
    });

    test('합류하는 중·합류한 뒤에는 다시 보내지 않는다', () async {
      final joinCompleter = Completer<JoinedBand>();
      final repository = _FakeBandJoinRepository(joinCompleter: joinCompleter);
      final container = _confirming(repository);

      final first = _viewModel(container).join();
      expect(_state(container).joining, isTrue);
      await _viewModel(container).join();
      _viewModel(container).cancelConfirm();
      joinCompleter.complete(_band);
      await first;
      await _viewModel(container).join();

      expect(repository.joined, hasLength(1));
      expect(_state(container).confirming, isTrue);
    });

    for (final reason in [
      BandFailureReason.inviteNotFound,
      BandFailureReason.alreadyMember,
    ]) {
      test('${reason.name}면 시트를 닫고 입력칸 안내로 옮기고, 코드를 고치면 지운다', () async {
        final repository = _FakeBandJoinRepository()
          ..joinError = BandFailure(reason);
        final container = _confirming(repository);

        await _viewModel(container).join();

        expect(_state(container).confirming, isFalse);
        expect(_state(container).codeFailure, reason);
        expect(_state(container).joinFailure, isNull);
        expect(_state(container).joined, isNull);
        expect(_state(container).canConfirm, isFalse);
        _viewModel(container).changeCode('K7QY');
        expect(_state(container).codeFailure, isNull);
        expect(_state(container).canConfirm, isTrue);
      });
    }

    test('연결 실패면 시트를 둔 채 안내하고 다시 누를 수 있다', () async {
      final repository = _FakeBandJoinRepository()
        ..joinError = const BandFailure(BandFailureReason.network);
      final container = _confirming(repository);

      await _viewModel(container).join();

      expect(_state(container).confirming, isTrue);
      expect(_state(container).joinFailure, BandFailureReason.network);
      repository.joinError = null;
      await _viewModel(container).join();
      expect(_state(container).joined, _band);
      expect(_state(container).joinFailure, isNull);
    });

    test('회원이 없으면 세션을 끝내라고 알린다', () async {
      final expiry = SessionExpiry();
      final repository = _FakeBandJoinRepository()
        ..joinError = const BandFailure(BandFailureReason.userNotFound);
      final container = _confirming(repository, expiry);
      final notified = expectLater(expiry.stream, emits('USER_005'));

      await _viewModel(container).join();

      await notified;
    });
  });
}

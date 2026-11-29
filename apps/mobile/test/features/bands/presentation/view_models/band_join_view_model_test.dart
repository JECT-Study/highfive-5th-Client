import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/network/session_expiry.dart';
import 'package:highfive/features/bands/data/repositories/band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_invite.dart';
import 'package:highfive/features/bands/presentation/providers/band_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_join_view_model.dart';

const BandInvite _invite = (
  id: 12,
  name: '소음공장',
  profileImageUrl: null,
  leaderNickname: '김스피커',
  genreNames: ['락/인디'],
  careerLevelName: '1~3년 연주',
  introduction: '홍대 인디 밴드',
);

/// 서버 대신 조회·합류 결과를 돌려주고 받은 코드를 기록한다.
/// [find]·[joinCompleter]가 있으면 응답 시점을 테스트가 정하고, 오류가 있으면 실패한다.
class _FakeBandJoinRepository implements BandJoinRepository {
  _FakeBandJoinRepository({this.find, this.joinCompleter});

  final Completer<BandInvite>? find;
  final Completer<JoinedBand>? joinCompleter;
  Object? findError;
  Object? joinError;
  final found = <String>[];
  final joined = <String>[];

  @override
  Future<BandInvite> findByCode(String inviteCode) {
    found.add(inviteCode);
    if (findError case final error?) return Future.error(error);
    return find?.future ?? Future.value(_invite);
  }

  @override
  Future<JoinedBand> join(String inviteCode) {
    joined.add(inviteCode);
    if (joinError case final error?) return Future.error(error);
    return joinCompleter?.future ??
        Future.value((id: _invite.id, name: _invite.name));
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

/// 코드를 넣고 밴드를 찾아 확인 시트가 열린 상태.
Future<ProviderContainer> _inviteOpen(
  _FakeBandJoinRepository repository, [
  SessionExpiry? expiry,
]) async {
  final container = _container(repository, expiry);
  _viewModel(container).changeCode('k7qx');
  await _viewModel(container).findBand();
  return container;
}

void main() {
  group('코드 입력', () {
    test('대문자로 바꾸고 영문·숫자만 4자리까지 담는다', () {
      final container = _container(_FakeBandJoinRepository());

      _viewModel(container).changeCode('k7-q x9');

      expect(_state(container).code, 'K7QX');
    });

    test('4자리가 되기 전에는 찾을 수 없다', () async {
      final repository = _FakeBandJoinRepository();
      final container = _container(repository);

      _viewModel(container).changeCode('K7Q');
      expect(_state(container).canFind, isFalse);
      await _viewModel(container).findBand();

      expect(repository.found, isEmpty);
      _viewModel(container).changeCode('K7QX');
      expect(_state(container).canFind, isTrue);
    });
  });

  group('밴드 찾기', () {
    test('찾으면 시트에 보일 밴드를 담고 입력을 잠근다', () async {
      final repository = _FakeBandJoinRepository();
      final container = await _inviteOpen(repository);

      expect(repository.found, ['K7QX']);
      expect(_state(container).invite, _invite);
      expect(_state(container).locked, isTrue);
      _viewModel(container).changeCode('AAAA');
      expect(_state(container).code, 'K7QX');
    });

    test('찾는 중에는 다시 묻지 않는다', () async {
      final find = Completer<BandInvite>();
      final repository = _FakeBandJoinRepository(find: find);
      final container = _container(repository);
      _viewModel(container).changeCode('K7QX');

      final first = _viewModel(container).findBand();
      expect(_state(container).finding, isTrue);
      await _viewModel(container).findBand();
      find.complete(_invite);
      await first;

      expect(repository.found, hasLength(1));
      expect(_state(container).finding, isFalse);
    });

    for (final reason in [
      BandFailureReason.inviteNotFound,
      BandFailureReason.alreadyMember,
      BandFailureReason.network,
    ]) {
      test('${reason.name}면 입력칸 안내로 두고, 코드를 고치면 지운다', () async {
        final repository = _FakeBandJoinRepository()
          ..findError = BandFailure(reason);
        final container = _container(repository);
        _viewModel(container).changeCode('ZZZZ');

        await _viewModel(container).findBand();

        expect(_state(container).codeFailure, reason);
        expect(_state(container).invite, isNull);
        expect(_state(container).canFind, isFalse);
        _viewModel(container).changeCode('ZZZY');
        expect(_state(container).codeFailure, isNull);
        expect(_state(container).canFind, isTrue);
      });
    }

    test('회원이 없으면 세션을 끝내라고 알린다', () async {
      final expiry = SessionExpiry();
      final repository = _FakeBandJoinRepository()
        ..findError = const BandFailure(BandFailureReason.userNotFound);
      final container = _container(repository, expiry);
      _viewModel(container).changeCode('K7QX');
      final notified = expectLater(expiry.stream, emits('USER_005'));

      await _viewModel(container).findBand();

      await notified;
    });
  });

  group('시트', () {
    test('다시 입력하기는 시트를 닫고 코드는 남긴다', () async {
      final container = await _inviteOpen(_FakeBandJoinRepository());

      _viewModel(container).dismissInvite();

      expect(_state(container).invite, isNull);
      expect(_state(container).code, 'K7QX');
      expect(_state(container).locked, isFalse);
    });
  });

  group('합류', () {
    test('합류하면 찾은 밴드 요약을 joined에 담는다', () async {
      final repository = _FakeBandJoinRepository();
      final container = await _inviteOpen(repository);

      await _viewModel(container).join();

      expect(repository.joined, ['K7QX']);
      expect(_state(container).joined, _invite);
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
      final container = await _inviteOpen(repository);

      final first = _viewModel(container).join();
      expect(_state(container).joining, isTrue);
      await _viewModel(container).join();
      _viewModel(container).dismissInvite();
      joinCompleter.complete((id: _invite.id, name: _invite.name));
      await first;
      await _viewModel(container).join();

      expect(repository.joined, hasLength(1));
      expect(_state(container).invite, _invite);
    });

    for (final reason in [
      BandFailureReason.inviteNotFound,
      BandFailureReason.alreadyMember,
    ]) {
      test('${reason.name}면 시트를 닫고 입력칸 안내로 옮긴다', () async {
        final repository = _FakeBandJoinRepository();
        final container = await _inviteOpen(repository);
        repository.joinError = BandFailure(reason);

        await _viewModel(container).join();

        expect(_state(container).invite, isNull);
        expect(_state(container).codeFailure, reason);
        expect(_state(container).joinFailure, isNull);
        expect(_state(container).joined, isNull);
      });
    }

    test('연결 실패면 시트를 둔 채 안내하고 다시 누를 수 있다', () async {
      final repository = _FakeBandJoinRepository();
      final container = await _inviteOpen(repository);
      repository.joinError = const BandFailure(BandFailureReason.network);

      await _viewModel(container).join();

      expect(_state(container).invite, _invite);
      expect(_state(container).joinFailure, BandFailureReason.network);
      repository.joinError = null;
      await _viewModel(container).join();
      expect(_state(container).joined, _invite);
      expect(_state(container).joinFailure, isNull);
    });

    test('회원이 없으면 세션을 끝내라고 알린다', () async {
      final expiry = SessionExpiry();
      final repository = _FakeBandJoinRepository();
      final container = await _inviteOpen(repository, expiry);
      repository.joinError = const BandFailure(BandFailureReason.userNotFound);
      final notified = expectLater(expiry.stream, emits('USER_005'));

      await _viewModel(container).join();

      await notified;
    });
  });
}

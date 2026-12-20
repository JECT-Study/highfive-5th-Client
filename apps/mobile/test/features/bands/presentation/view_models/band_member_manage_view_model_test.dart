import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/band_profile_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';
import 'package:highfive/features/bands/models/band_profile.dart';
import 'package:highfive/features/bands/models/band_profile_form.dart';
import 'package:highfive/features/bands/presentation/providers/band_profile_providers.dart';
import 'package:highfive/features/bands/presentation/view_models/band_member_manage_view_model.dart';

/// 위임·내보내기 응답을 테스트가 [response]로 끝낸다.
class _Repository implements BandProfileRepository {
  var response = Completer<BandProfile>();
  final calls = <String>[];

  @override
  Future<BandProfile> delegateLeader(int bandId, int userId) {
    calls.add('leader:$userId');
    return response.future;
  }

  @override
  Future<BandProfile> removeMember(int bandId, int userId) {
    calls.add('remove:$userId');
    return response.future;
  }

  @override
  Future<BandProfile?> fetchProfile(int bandId) async => null;

  @override
  Future<List<MyBand>> fetchMyBands() async => const [];

  @override
  Future<BandInvite?> fetchInvite(int bandId) async => null;

  @override
  Future<BandProfileForm?> fetchForm(int bandId) async => null;

  @override
  Future<bool> updateProfile(int bandId, BandProfileForm form) async => false;
}

const _member = BandMember(userId: 7, nickname: '임선우', isLeader: false);
const _other = BandMember(userId: 8, nickname: '코코', isLeader: false);
const _profile = BandProfile(bandId: 3, name: '새벽세시', isMyBand: true);

void main() {
  late _Repository repository;
  late ProviderContainer container;

  setUp(() {
    repository = _Repository();
    container = ProviderContainer.test(
      overrides: [bandProfileRepositoryProvider.overrideWithValue(repository)],
    );
    container.listen(bandMemberManageProvider(3), (_, _) {});
  });

  BandMemberManageViewModel viewModel() =>
      container.read(bandMemberManageProvider(3).notifier);
  int revision() => container.read(bandMembersRevisionProvider);

  test('위임 중에는 그 팀원이 처리 중이고, 성공하면 프로필을 다시 읽게 한다', () async {
    final done = viewModel().delegate(_member);
    expect(container.read(bandMemberManageProvider(3)), 7);

    repository.response.complete(_profile);

    expect(await done, isTrue);
    expect(repository.calls, ['leader:7']);
    expect(container.read(bandMemberManageProvider(3)), isNull);
    expect(revision(), 1);
  });

  test('처리 중에 다시 누르면 다른 팀원이어도 보내지 않는다', () async {
    final first = viewModel().remove(_member);

    expect(await viewModel().delegate(_other), isFalse);
    expect(await viewModel().remove(_other), isFalse);

    repository.response.complete(_profile);
    await first;
    expect(repository.calls, ['remove:7']);
  });

  test('서버가 거절하면 실패를 던지고 서버 값을 다시 읽게 한다', () async {
    repository.response.completeError(
      const BandFailure(BandFailureReason.unknown),
    );

    await expectLater(viewModel().remove(_member), throwsA(isA<BandFailure>()));
    expect(container.read(bandMemberManageProvider(3)), isNull);
    expect(revision(), 1);
  });

  test('연결 실패는 바뀐 게 없어 그대로 두고 다시 누를 수 있다', () async {
    repository.response.completeError(
      const BandFailure(BandFailureReason.network),
    );

    await expectLater(
      viewModel().delegate(_member),
      throwsA(isA<BandFailure>()),
    );
    expect(revision(), 0);

    repository.response = Completer()..complete(_profile);
    expect(await viewModel().delegate(_member), isTrue);
  });

  test('위임 중에 화면이 닫혀도 끝나면 프로필·내 밴드를 다시 읽게 한다', () async {
    final subscription = container.listen(
      bandMemberManageProvider(3),
      (_, _) {},
    );
    container.listen(bandMembersRevisionProvider, (_, _) {});
    final done = viewModel().delegate(_member);

    subscription.close();
    container.invalidate(bandMemberManageProvider(3));
    await container.pump();
    repository.response.complete(_profile);
    await done;

    expect(revision(), 1);
  });
}

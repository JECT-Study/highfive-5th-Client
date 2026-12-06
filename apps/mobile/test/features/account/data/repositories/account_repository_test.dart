import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/error/app_exception.dart';
import 'package:highfive/features/account/data/dto/withdrawal_band_dto.dart';
import 'package:highfive/features/account/data/repositories/account_repository.dart';
import 'package:highfive/features/account/data/services/account_service.dart';
import 'package:highfive/features/account/models/account_failure.dart';

class _FakeAccountService implements AccountService {
  _FakeAccountService({
    this.bands = const [],
    this.members = const {},
    this.bandErrors = const {},
    this.bandsError,
  });

  final List<WithdrawalMyBandDto> bands;
  final Map<int, List<WithdrawalBandRole>> members;
  final Map<int, AppException> bandErrors;
  final AppException? bandsError;
  final fetchedBandIds = <int>[];

  @override
  Future<List<WithdrawalMyBandDto>> fetchMyBands(CancelToken _) async {
    if (bandsError case final error?) throw error;
    return bands;
  }

  @override
  Future<WithdrawalBandMembersDto> fetchBandMembers(
    int bandId,
    CancelToken _,
  ) async {
    fetchedBandIds.add(bandId);
    if (bandErrors[bandId] case final error?) throw error;
    return WithdrawalBandMembersDto(
      members: [
        for (final role in members[bandId]!)
          WithdrawalBandMemberDto(role: role),
      ],
    );
  }
}

WithdrawalMyBandDto _band(int id, String name, WithdrawalBandRole role) =>
    WithdrawalMyBandDto(bandId: id, name: name, role: role);

const _leader = WithdrawalBandRole.leader;
const _member = WithdrawalBandRole.member;

void main() {
  test('대표자인 밴드만 팀원을 보고, 팀원이 있으면 위임 필요·혼자면 함께 삭제로 나눈다', () async {
    final service = _FakeAccountService(
      bands: [
        _band(1, '소음공장', _leader),
        _band(2, '오프비트', _member),
        _band(3, '롹롹', _leader),
      ],
      members: {
        1: [_leader, _member, _member, _member],
        3: [_leader],
      },
    );

    final check = await RemoteAccountRepository(service).checkWithdrawal();

    expect(service.fetchedBandIds, unorderedEquals([1, 3]));
    expect(check.blocked, isTrue);
    expect(check.blockingBands, [(id: 1, name: '소음공장', teammateCount: 3)]);
    expect(check.deletedBands, [(id: 3, name: '롹롹', teammateCount: 0)]);
  });

  test('대표자인 밴드가 없으면 막히지도, 함께 삭제되지도 않는다', () async {
    final check = await RemoteAccountRepository(
      _FakeAccountService(bands: [_band(2, '오프비트', _member)]),
    ).checkWithdrawal();

    expect(check.blocked, isFalse);
    expect(check.deletedBands, isEmpty);
  });

  test('그 사이 삭제된 밴드(BAND_004)는 빼고 본다', () async {
    final check = await RemoteAccountRepository(
      _FakeAccountService(
        bands: [_band(1, '소음공장', _leader)],
        bandErrors: {1: const ApiException(statusCode: 404, code: 'BAND_004')},
      ),
    ).checkWithdrawal();

    expect(check.blocked, isFalse);
    expect(check.deletedBands, isEmpty);
  });

  test('서버 오류는 이유별 AccountFailure로 바꾼다', () async {
    Future<AccountFailureReason> reasonOf(_FakeAccountService service) async {
      try {
        await RemoteAccountRepository(service).checkWithdrawal();
      } on AccountFailure catch (failure) {
        return failure.reason;
      }
      fail('AccountFailure를 던져야 한다');
    }

    expect(
      await reasonOf(_FakeAccountService(bandsError: const NetworkException())),
      AccountFailureReason.network,
    );
    expect(
      await reasonOf(
        _FakeAccountService(
          bands: [_band(1, '소음공장', _leader)],
          bandErrors: {1: const ApiException(statusCode: 500)},
        ),
      ),
      AccountFailureReason.unknown,
    );
  });

  test('탈퇴 API가 아직 없어 notReady로 막는다', () async {
    await expectLater(
      RemoteAccountRepository(_FakeAccountService()).withdraw(),
      throwsA(
        isA<AccountFailure>().having(
          (failure) => failure.reason,
          'reason',
          AccountFailureReason.notReady,
        ),
      ),
    );
  });
}

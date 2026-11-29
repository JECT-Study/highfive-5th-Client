import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/features/bands/data/repositories/fake_band_join_repository.dart';
import 'package:highfive/features/bands/models/band_failure.dart';

Matcher _failsWith(BandFailureReason reason) => throwsA(
  isA<BandFailure>().having((failure) => failure.reason, 'reason', reason),
);

void main() {
  late FakeBandJoinRepository repository;

  setUp(() => repository = FakeBandJoinRepository());

  test('있는 코드는 밴드 요약을 돌려준다', () async {
    final invite = await repository.findByCode('K7QX');

    expect(invite.id, 1);
    expect(invite.name, isNotEmpty);
  });

  test('없는 코드는 inviteNotFound', () {
    expect(
      repository.findByCode('ZZZZ'),
      _failsWith(BandFailureReason.inviteNotFound),
    );
    expect(
      repository.join('ZZZZ'),
      _failsWith(BandFailureReason.inviteNotFound),
    );
  });

  test('이미 속한 밴드는 alreadyMember', () {
    expect(
      repository.findByCode('AB12'),
      _failsWith(BandFailureReason.alreadyMember),
    );
  });

  test('합류하면 같은 코드로 다시 찾을 때 alreadyMember', () async {
    final joined = await repository.join('K7QX');

    expect(joined.id, 1);
    expect(
      repository.findByCode('K7QX'),
      _failsWith(BandFailureReason.alreadyMember),
    );
    expect(
      repository.join('K7QX'),
      _failsWith(BandFailureReason.alreadyMember),
    );
  });

  test('밴드 목록이 비면 모든 코드가 inviteNotFound (prod)', () {
    final empty = FakeBandJoinRepository(invites: const {});

    expect(
      empty.findByCode('K7QX'),
      _failsWith(BandFailureReason.inviteNotFound),
    );
  });
}

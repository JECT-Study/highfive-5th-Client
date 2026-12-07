import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/band_profile_repository.dart';
import '../../models/band_failure.dart';
import '../../models/band_profile.dart';
import '../providers/band_profile_providers.dart';

/// 내 밴드 팀원 관리(대표자 위임·내보내기)의 상태와 명령. 상태는 지금 처리 중인 팀원의 `userId`다.
///
/// 한 번에 하나만 보낸다. 끝나면(실패 포함) [bandMembersRevisionProvider]를 올려
/// 프로필·내 밴드 목록을 서버 값으로 다시 읽는다. 연결 실패는 아무것도 바뀌지 않았으니 그대로 둔다.
final bandMemberManageProvider = NotifierProvider.autoDispose
    .family<BandMemberManageViewModel, int?, int>(
      BandMemberManageViewModel.new,
    );

class BandMemberManageViewModel extends Notifier<int?> {
  BandMemberManageViewModel(this.bandId);

  final int bandId;

  @override
  int? build() => null;

  /// [member]에게 대표자를 넘긴다. 진행 중이면 false. 실패하면 [BandFailure]를 던진다.
  Future<bool> delegate(BandMember member) => _run(
    member,
    (repository) => repository.delegateLeader(bandId, member.userId),
  );

  /// [member]를 밴드에서 내보낸다. 진행 중이면 false. 실패하면 [BandFailure]를 던진다.
  Future<bool> remove(BandMember member) => _run(
    member,
    (repository) => repository.removeMember(bandId, member.userId),
  );

  Future<bool> _run(
    BandMember member,
    Future<BandProfile> Function(BandProfileRepository repository) command,
  ) async {
    if (state != null) return false;
    state = member.userId;
    // 화면이 닫혀도 결과를 반영하도록 먼저 잡아 둔다 (앱 전체 Provider라 살아 있다).
    final revision = ref.read(bandMembersRevisionProvider.notifier);
    try {
      await command(ref.read(bandProfileRepositoryProvider));
      revision.bump();
      return true;
    } on BandFailure catch (failure) {
      if (failure.reason != BandFailureReason.network) revision.bump();
      rethrow;
    } finally {
      if (ref.mounted) state = null;
    }
  }
}

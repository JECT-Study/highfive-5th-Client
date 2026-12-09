import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/sdk/link_opener.dart';
import '../../data/repositories/band_profile_repository.dart';
import '../../models/band_profile.dart';

/// 밴드 프로필 저장소 연결 Provider (docs/api/band-profile.md).
/// 테스트는 overrides로 바꿔 끼운다.
final bandProfileRepositoryProvider = Provider<BandProfileRepository>(
  (ref) => getIt<BandProfileRepository>(),
);

/// 외부 링크 열기 연결 Provider (SNS·영상 링크). 테스트는 overrides로 바꿔 끼운다.
final bandProfileLinkOpenerProvider = Provider<LinkOpener>(
  (ref) => getIt<LinkOpener>(),
);

/// 대표자 위임·팀원 내보내기·프로필 수정으로 밴드가 바뀐 횟수. 바뀌면 밴드 프로필·내 밴드 목록을 다시 읽고,
/// 라우터는 대표 밴드를 기억해 둔 다른 기능(공연 만들기 주최 밴드)을 비운다.
final bandMembersRevisionProvider = NotifierProvider<BandMembersRevision, int>(
  BandMembersRevision.new,
);

class BandMembersRevision extends Notifier<int> {
  @override
  int build() => 0;

  void bump() => state++;
}

/// 현재 계정의 밴드 목록 (마이페이지 `내 밴드`). 계정이 바뀌면 라우터가 invalidate한다.
final myBandsProvider = FutureProvider.autoDispose<List<MyBand>>((ref) {
  ref.watch(bandMembersRevisionProvider);
  return ref.watch(bandProfileRepositoryProvider).fetchMyBands();
}, retry: (_, _) => null);

/// 밴드 [bandId]의 프로필. 화면을 닫으면 버리고, 다시 열면 새로 읽는다.
/// null이면 없는 밴드다. 실패하면 화면이 "다시 시도"를 보인다.
final bandProfileProvider = FutureProvider.autoDispose
    .family<BandProfile?, int>((ref, bandId) {
      ref.watch(bandMembersRevisionProvider);
      return ref.watch(bandProfileRepositoryProvider).fetchProfile(bandId);
    }, retry: (_, _) => null);

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/sdk/link_opener.dart';
import '../../../../core/sdk/share_sheet.dart';
import '../../data/repositories/band_profile_repository.dart';
import '../../models/band_profile.dart';

/// 밴드 프로필 저장소 연결 Provider. 지금은 가짜 구현이다 (docs/api/band-profile.md).
/// 테스트는 overrides로 바꿔 끼운다.
final bandProfileRepositoryProvider = Provider<BandProfileRepository>(
  (ref) => getIt<BandProfileRepository>(),
);

/// 시스템 공유 시트 연결 Provider (내 밴드의 코드 공유하기). 테스트는 overrides로 바꿔 끼운다.
///
/// 코드 합류(JECT-185)의 `shareSheetProvider`와 같은 역할이다. 두 브랜치가 develop에 모이면 하나로 합친다.
final bandProfileShareSheetProvider = Provider<ShareSheet>(
  (ref) => getIt<ShareSheet>(),
);

/// 외부 링크 열기 연결 Provider (SNS·영상 링크). 테스트는 overrides로 바꿔 끼운다.
final bandProfileLinkOpenerProvider = Provider<LinkOpener>(
  (ref) => getIt<LinkOpener>(),
);

/// 현재 계정의 밴드 목록 (마이페이지 `내 밴드`). 계정이 바뀌면 라우터가 invalidate한다.
final myBandsProvider = FutureProvider.autoDispose<List<MyBand>>(
  (ref) => ref.watch(bandProfileRepositoryProvider).fetchMyBands(),
  retry: (_, _) => null,
);

/// 밴드 [bandId]의 프로필. 화면을 닫으면 버리고, 다시 열면 새로 읽는다.
/// null이면 없는 밴드다. 실패하면 화면이 "다시 시도"를 보인다.
final bandProfileProvider = FutureProvider.autoDispose
    .family<BandProfile?, int>(
      (ref, bandId) =>
          ref.watch(bandProfileRepositoryProvider).fetchProfile(bandId),
      retry: (_, _) => null,
    );

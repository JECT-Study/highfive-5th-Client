import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../../core/network/session_expiry.dart';
import '../../../../core/sdk/share_sheet.dart';
import '../../data/repositories/band_join_repository.dart';
import '../../data/repositories/band_repository.dart';
import '../../models/band_options.dart';

/// 밴드 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final bandRepositoryProvider = Provider<BandRepository>(
  (ref) => getIt<BandRepository>(),
);

/// 코드 합류 저장소 연결 Provider. 지금은 가짜 구현이다 (docs/api/band-join.md).
/// 테스트는 overrides로 바꿔 끼운다.
final bandJoinRepositoryProvider = Provider<BandJoinRepository>(
  (ref) => getIt<BandJoinRepository>(),
);

/// 서버가 회원이 없다고 할 때(`USER_005`) 세션을 끝내라고 알리는 통로.
/// 세션 ViewModel(auth)이 듣고 로그아웃한다. 테스트는 overrides로 바꿔 끼운다.
final bandSessionExpiryProvider = Provider<SessionExpiry>(
  (ref) => getIt<SessionExpiry>(),
);

/// 시스템 공유 시트 연결 Provider (방 코드 공유). 테스트는 overrides로 바꿔 끼운다.
final shareSheetProvider = Provider<ShareSheet>((ref) => getIt<ShareSheet>());

/// 장르·포지션·연주 기간·지역 선택지 (`GET /api/v1/codes`). 밴드 정보 화면이 열릴 때 읽는다.
/// 저장소가 캐시하므로 다시 열어도 서버에 다시 묻지 않는다. 실패하면 화면이 "다시 시도"를 보인다.
final bandOptionsProvider = FutureProvider.autoDispose<BandOptions>(
  (ref) => ref.read(bandRepositoryProvider).fetchOptions(),
  retry: (_, _) => null,
);

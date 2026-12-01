import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/band_repository.dart';
import '../../models/band_options.dart';

/// 밴드 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final bandRepositoryProvider = Provider<BandRepository>(
  (ref) => getIt<BandRepository>(),
);

/// 장르·포지션·연주 기간·지역 선택지 (`GET /api/v1/codes`). 밴드 정보 화면이 열릴 때 읽는다.
/// 저장소가 캐시하므로 다시 열어도 서버에 다시 묻지 않는다. 실패하면 화면이 "다시 시도"를 보인다.
final bandOptionsProvider = FutureProvider.autoDispose<BandOptions>(
  (ref) => ref.read(bandRepositoryProvider).fetchOptions(),
  retry: (_, _) => null,
);

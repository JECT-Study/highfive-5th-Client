import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../recruitments/data/repositories/recruit_post_repository.dart';

/// 공연 페이지에서 공고를 마감·삭제할 때 쓰는 모집 공고 저장소. 테스트는 overrides로 바꿔 끼운다.
final concertRecruitPostRepositoryProvider = Provider<RecruitPostRepository>(
  (ref) => getIt<RecruitPostRepository>(),
  dependencies: const [],
);

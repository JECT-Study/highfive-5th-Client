import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../../recruitments/data/repositories/recruit_post_list_repository.dart';

/// 홈 `지금 팀을 모집 중인 공연`이 읽는 공고 목록 저장소. 팀 모집 기능의 저장소를 그대로 쓴다.
/// 테스트는 overrides로 바꿔 끼운다.
final homeRecruitPostRepositoryProvider = Provider<RecruitPostListRepository>(
  (ref) => getIt<RecruitPostListRepository>(),
  dependencies: const [],
);

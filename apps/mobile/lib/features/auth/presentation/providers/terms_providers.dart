import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/locator.dart';
import '../../data/repositories/terms_repository.dart';
import '../../models/term.dart';

/// 약관 저장소 연결 Provider. 테스트는 overrides로 바꿔 끼운다.
final termsRepositoryProvider = Provider<TermsRepository>(
  (ref) => getIt<TermsRepository>(),
);

/// 설정에서 여는 약관 하나 ([code]: `SERVICE`·`PRIVACY`). 목록에 없으면 null.
/// 자동 재시도는 끈다. 실패하면 화면이 "다시 시도"를 보인다.
final termByCodeProvider = FutureProvider.autoDispose.family<Term?, String>((
  ref,
  code,
) async {
  final terms = await ref.watch(termsRepositoryProvider).fetchTerms();
  return terms.where((term) => term.code == code).firstOrNull;
}, retry: (_, _) => null);

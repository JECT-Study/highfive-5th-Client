import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/terms_failure.dart';
import '../providers/terms_providers.dart';
import '../widgets/term_web_page.dart';

/// 설정 > 이용약관·개인정보 처리방침. 약관 목록을 받아 [code] 약관의 본문을 연다.
///
/// 약관 동의 시트 없이 열리므로 목록을 직접 받는다. 본문 주소가 아직 없으면 준비 중 안내.
class TermDocumentView extends ConsumerWidget {
  const TermDocumentView({super.key, required this.code, required this.title});

  /// 약관 종류 (`SERVICE`·`PRIVACY`).
  final String code;

  /// 목록을 받기 전에 보이는 제목 (설정 줄 이름).
  final String title;

  static const serviceCode = 'SERVICE';
  static const privacyCode = 'PRIVACY';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final term = ref.watch(termByCodeProvider(code));
    final loaded = term.value;
    return TermWebPage(
      title: loaded?.title ?? title,
      url: loaded?.contentUrl,
      body: switch (term) {
        AsyncValue(isLoading: true) => const LoadingView(),
        AsyncError(:final error) => ErrorView(
          message:
              error is TermsFailure &&
                  error.reason == TermsFailureReason.network
              ? '네트워크 상태를 확인하고 다시 시도해 주세요.'
              : '잠시 후 다시 시도해 주세요.',
          actionLabel: '다시 시도',
          onAction: () => ref.invalidate(termByCodeProvider(code)),
        ),
        _ => const EmptyView(message: '약관 내용을 준비 중이에요.'),
      },
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../view_models/terms_view_model.dart';
import '../widgets/term_web_page.dart';

/// 약관 상세 (Figma `1965:11556`). 약관 동의 시트의 "보기"로 시트 위에 쌓인다.
/// 본문은 서버가 준 `contentUrl` 페이지를 WebView로 보여 준다.
/// 뒤로 가면 시트로 돌아오고, 시트 아래 화면이 남아 있어 고른 체크도 그대로다.
class TermsDetailView extends ConsumerWidget {
  const TermsDetailView({super.key, required this.termId});

  final int termId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // 목록은 시트가 이미 받아 두었다. 같은 ViewModel에서 이 약관을 찾는다.
    final term = ref
        .watch(termsViewModelProvider)
        .value
        ?.terms
        .where((term) => term.id == termId)
        .firstOrNull;
    return TermWebPage(title: term?.title, url: term?.contentUrl);
  }
}

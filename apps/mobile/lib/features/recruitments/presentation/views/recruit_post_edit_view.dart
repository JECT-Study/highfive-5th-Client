import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/recruit_post_failure.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_form_view_model.dart';
import '../widgets/recruit_post_form.dart';

/// 모집 공고 수정 (Figma `공고 수정` 1448:5924 중 모집 정보·공고 소개).
///
/// 공연 페이지의 공고 관리 → 공고 수정으로 들어온다. 공고를 읽어 작성과 같은 폼을 채운다.
/// Figma 수정 화면의 공연 정보·모집 팀 수·셋리스트는 공고 API가 받지 않아 넣지 않는다 (정보 수정에서 고친다).
class RecruitPostEditView extends ConsumerWidget {
  const RecruitPostEditView({
    super.key,
    required this.recruitPostId,
    required this.onClose,
    required this.onSaved,
  });

  /// 주소의 공고 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 없는 공고 안내를 보인다.
  final int? recruitPostId;
  final VoidCallback onClose;
  final VoidCallback onSaved;

  static const formKey = ValueKey('recruitPostEdit_form');

  static const _missing = '공고를 찾을 수 없어요. 이미 삭제된 공고일 수 있어요.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recruitPostId = this.recruitPostId;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: '모집 공고 수정',
        leading: AppIconButton(
          key: const ValueKey('recruitPostEdit_close'),
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        child: recruitPostId == null
            ? _unavailable(_missing)
            : switch (ref.watch(recruitPostEditableProvider(recruitPostId))) {
                AsyncValue(
                  error: RecruitPostFailure(
                    reason: RecruitPostFailureReason.postMissing,
                  ),
                ) =>
                  _unavailable(_missing),
                AsyncValue(hasError: true, isLoading: false) => ErrorView(
                  message: '공고를 불러오지 못했어요. 다시 시도해 주세요.',
                  actionLabel: '다시 시도',
                  onAction: () => ref.invalidate(
                    recruitPostEditableProvider(recruitPostId),
                  ),
                ),
                AsyncValue(value: final post?, isLoading: false) =>
                  post.closed
                      ? _unavailable('마감된 공고는 수정할 수 없어요.')
                      : RecruitPostForm(
                          key: formKey,
                          provider: recruitPostEditProvider(recruitPostId),
                          performDate: post.performDate,
                          submitLabel: '수정 완료',
                          onClose: onClose,
                          onSaved: (_) => onSaved(),
                        ),
                _ => const LoadingView(),
              },
      ),
    );
  }

  Widget _unavailable(String message) =>
      ErrorView(message: message, actionLabel: '공연 페이지로', onAction: onClose);
}

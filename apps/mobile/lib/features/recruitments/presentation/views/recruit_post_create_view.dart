import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../performances/models/concert_detail.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_form_view_model.dart';
import '../widgets/recruit_post_created_sheet.dart';
import '../widgets/recruit_post_form.dart';

/// 모집 공고 작성 (Figma `모집 공고작성` 1760:8662, 완료 시트 1770:19893).
///
/// 공연 페이지의 "모집 공고 올리기" → "네, 불러올게요"로 들어온다. 공연을 다시 읽어 주최 대표자이고
/// 공고가 없을 때만 폼을 보인다. 공고를 올리면 완료 시트에서 고른 행동을 [onCreated]로 넘긴다.
class RecruitPostCreateView extends ConsumerWidget {
  const RecruitPostCreateView({
    super.key,
    required this.concertId,
    required this.onClose,
    required this.onCreated,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 없는 공연 안내를 보인다.
  final int? concertId;

  /// 공연 페이지로 돌아간다. 공고 상태가 바뀌었을 수 있어 공연 페이지가 다시 읽는다.
  final VoidCallback onClose;
  final ValueChanged<RecruitPostCreatedAction> onCreated;

  static const formKey = ValueKey('recruitPostCreate_form');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concertId = this.concertId;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: '모집 공고 작성',
        leading: AppIconButton(
          key: const ValueKey('recruitPostCreate_close'),
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        child: concertId == null
            ? _unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.')
            : switch (ref.watch(recruitPostConcertProvider(concertId))) {
                AsyncValue(error: ApiException(code: 'CONCERT_001')) =>
                  _unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'),
                AsyncValue(error: ApiException(code: 'AUTH_005')) =>
                  _unavailable('이 공연에 참여한 팀만 볼 수 있어요.'),
                AsyncValue(hasError: true, isLoading: false) => ErrorView(
                  message: '공연 정보를 불러오지 못했어요. 다시 시도해 주세요.',
                  actionLabel: '다시 시도',
                  onAction: () =>
                      ref.invalidate(recruitPostConcertProvider(concertId)),
                ),
                AsyncValue(value: final concert?, isLoading: false) =>
                  switch (concert) {
                    ConcertDetail(recruitment: _?) => _unavailable(
                      '이미 모집 공고가 있는 공연이에요.',
                    ),
                    ConcertDetail(
                      myPermissions: ConcertPermissions(isHostLeader: false),
                    ) =>
                      _unavailable('주최 팀 대표자만 모집 공고를 올릴 수 있어요.'),
                    _ => RecruitPostForm(
                      key: formKey,
                      provider: recruitPostCreateProvider(concert.concertId),
                      performDate: switch (concert.performDate) {
                        final date? => DateTime.tryParse(date),
                        null => null,
                      },
                      submitLabel: '공고 올리기',
                      onClose: onClose,
                      onSaved: (_) async =>
                          onCreated(await showRecruitPostCreatedSheet(context)),
                    ),
                  },
                _ => const LoadingView(),
              },
      ),
    );
  }

  Widget _unavailable(String message) =>
      ErrorView(message: message, actionLabel: '공연 페이지로', onAction: onClose);
}

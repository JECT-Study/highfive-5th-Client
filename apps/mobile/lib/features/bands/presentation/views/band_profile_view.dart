import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_failure.dart';
import '../../models/band_profile.dart';
import '../providers/band_profile_providers.dart';
import '../view_models/band_member_manage_view_model.dart';
import '../widgets/band_profile_content.dart';
import '../widgets/band_member_menu_sheet.dart';
import '../widgets/band_profile_header.dart';
import '../widgets/band_report_sheet.dart';

/// 밴드 프로필 (기능명세서 6).
///
/// 서버가 준 [BandProfile.isMyBand]로 두 Figma 중 하나를 그린다.
/// 내 밴드는 `내 밴드`(2216:137727, 팀원 없음 2216:137806), 다른 팀은 `밴드 프로필`(2217:124048)이다.
/// 내가 대표자면 팀원 ⋯로 대표자 위임·내보내기를 한다 (시트 1439:11648, 팝업 1439:11867·1477:7499).
/// 다른 팀이면 상단 ⋮로 신고 시트(`다른밴드프로필-신고하기`)를 연다. 서버에 밴드 신고 API가 없어 보내지 않는다.
class BandProfileView extends ConsumerWidget {
  const BandProfileView({
    super.key,
    required this.bandId,
    required this.onClose,
    this.onConcertTap,
    this.onEdit,
    this.inquiryAction,
    this.now,
  });

  /// 주소에서 읽은 밴드 ID. 잘못된 주소면 null이고 '찾을 수 없음'을 보인다.
  final int? bandId;
  final VoidCallback onClose;

  /// 우리 밴드 공연 카드를 누르면 그 공연 페이지로 간다. null이면 카드를 누를 수 없다.
  final ValueChanged<int>? onConcertTap;

  /// 프로필 수정하기 (내 밴드에만 보인다). null이면 버튼이 꺼진다.
  final VoidCallback? onEdit;

  /// 다른 팀 프로필에서 앱이 현재 계정의 문의 권한과 채팅방 이동을 연결한다.
  final Widget Function(int bandId)? inquiryAction;

  /// 지금 시각(D-day 기준). 없으면 기기 시각이다. 테스트에서 날짜를 정할 때만 넘긴다.
  final DateTime? now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bandId = this.bandId;
    final profile = bandId == null
        ? const AsyncData<BandProfile?>(null)
        : ref.watch(bandProfileProvider(bandId));
    final isMyBand = profile.value?.isMyBand ?? false;
    // 신고 ⋮는 서버가 isMyBand false로 준 이 주소의 프로필에만 둔다. 읽는 중(이전 프로필을 보이며
    // 다시 읽는 중 포함)·오류·없는 밴드·다른 밴드 응답처럼 신고 대상을 모르면 두지 않는다.
    final reportable = switch (profile) {
      AsyncValue(isLoading: false, hasError: false, value: final value?) =>
        value.bandId == bandId && !value.isMyBand,
      _ => false,
    };
    final pending = bandId == null
        ? null
        : ref.watch(bandMemberManageProvider(bandId));

    Future<void> manage(BandMember member) async {
      if (bandId == null) return;
      final action = await showBandMemberMenuSheet(context, member);
      if (action == null || !context.mounted) return;
      final name = member.nickname;
      final confirmed = await switch (action) {
        BandMemberAction.delegate => showAppDialog(
          context,
          title: '대표자를 $name님으로 변경할까요?',
          message: '변경한 뒤에는 $name님만 다시 바꿀 수 있어요.',
          notice: '입금 확인·팀원 관리, 대표자 채팅과 문의 채팅은 관리자만 쓸 수 있어요.',
          cancelLabel: '취소',
          confirmLabel: '대표자 변경하기',
        ),
        BandMemberAction.remove => showAppDialog(
          context,
          title: '$name님을 내보낼까요?',
          message: '밴드와 참여 중인 공연에서 빠져요.\n내보내도 방 코드로 다시 합류할 수 있어요.',
          cancelLabel: '취소',
          confirmLabel: '내보내기',
          destructive: true,
        ),
      };
      if (!confirmed || !context.mounted) return;
      final viewModel = ref.read(bandMemberManageProvider(bandId).notifier);
      try {
        switch (action) {
          case BandMemberAction.delegate:
            await viewModel.delegate(member);
          case BandMemberAction.remove:
            await viewModel.remove(member);
        }
      } on BandFailure catch (failure) {
        if (!context.mounted) return;
        showAppToast(context, switch ((failure.reason, action)) {
          (BandFailureReason.network, _) => '네트워크 상태를 확인하고 다시 시도해 주세요.',
          (_, BandMemberAction.delegate) => '대표자를 변경하지 못했어요. 다시 시도해 주세요.',
          (_, BandMemberAction.remove) => '$name님을 내보내지 못했어요. 다시 시도해 주세요.',
        });
      }
    }

    return Scaffold(
      appBar: AppTopBar(
        title: isMyBand ? '내 밴드' : '밴드 프로필',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
        // 응답을 새로 받으면(다시 읽기·계정 전환·다른 주소) 값이 같아도 새 버튼이 되어
        // 열려 있던 신고 시트를 닫는다.
        trailing: reportable
            ? BandReportMenuButton(key: ObjectKey(profile))
            : null,
      ),
      body: SafeArea(
        // 위임·내보내기 뒤 다시 읽는 동안에는 보던 프로필을 그대로 둔다.
        child: profile.when(
          skipLoadingOnReload: true,
          skipLoadingOnRefresh: false,
          loading: () => const LoadingView.detail(),
          error: (error, _) => ErrorView(
            message: switch (error) {
              BandFailure(reason: BandFailureReason.network) =>
                '네트워크 상태를 확인하고 다시 시도해 주세요.',
              _ => '밴드 프로필을 불러오지 못했어요. 다시 시도해 주세요.',
            },
            actionLabel: '다시 시도',
            loading: profile.isLoading,
            onAction: () {
              if (bandId == null || profile.isLoading) return;
              ref.invalidate(bandProfileProvider(bandId));
            },
          ),
          data: (profile) => profile == null
              ? const EmptyView(message: '밴드를 찾을 수 없어요. 해체됐거나 주소가 바뀌었을 수 있어요.')
              : _Profile(
                  profile: profile,
                  today: now ?? DateTime.now(),
                  onConcertTap: onConcertTap,
                  onEdit: onEdit,
                  inquiryAction: profile.isMyBand
                      ? null
                      : inquiryAction?.call(profile.bandId),
                  // 대표자만 팀원을 관리한다. 처리 중에는 ⋯를 막는다.
                  onMemberMenu: profile.amLeader && pending == null
                      ? manage
                      : null,
                ),
        ),
      ),
    );
  }
}

/// 프로필 본문. 섹션은 Figma 순서대로 아래에 하나씩 붙인다.
class _Profile extends StatelessWidget {
  const _Profile({
    required this.profile,
    required this.today,
    required this.onConcertTap,
    required this.onEdit,
    required this.inquiryAction,
    required this.onMemberMenu,
  });

  final BandProfile profile;
  final DateTime today;
  final Widget? inquiryAction;
  final ValueChanged<int>? onConcertTap;
  final VoidCallback? onEdit;
  final ValueChanged<BandMember>? onMemberMenu;

  @override
  Widget build(BuildContext context) {
    return ListView(
      // Figma: 상단 바 아래 4, 좌우 20.
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x1,
        AppSpacing.x5,
        AppSpacing.x5,
      ),
      children: [
        // Figma: 헤더 아래 27, 섹션 사이 30 → 가까운 토큰 32로 맞춘다.
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x8,
          children: [
            BandProfileHeader(profile: profile, onEdit: onEdit),
            ?inquiryAction,
            BandProfileContent(
              profile: profile,
              today: today,
              onConcertTap: onConcertTap,
              onMemberMenu: onMemberMenu,
            ),
          ],
        ),
      ],
    );
  }
}

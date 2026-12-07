import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_failure.dart';
import '../../models/band_profile.dart';
import '../providers/band_profile_providers.dart';
import '../widgets/band_concerts_section.dart';
import '../widgets/band_members_section.dart';
import '../widgets/band_profile_header.dart';
import '../widgets/band_profile_sections.dart';

/// 밴드 프로필 (기능명세서 6, 읽기 전용).
///
/// 서버가 준 [BandProfile.isMyBand]로 두 Figma 중 하나를 그린다.
/// 내 밴드는 `내 밴드`(2216:137727, 팀원 없음 2216:137806), 다른 팀은 `밴드 프로필`(2217:124048)이다.
class BandProfileView extends ConsumerWidget {
  const BandProfileView({
    super.key,
    required this.bandId,
    required this.onClose,
    this.onConcertTap,
    this.inquiryAction,
    this.now,
  });

  /// 주소에서 읽은 밴드 ID. 잘못된 주소면 null이고 '찾을 수 없음'을 보인다.
  final int? bandId;
  final VoidCallback onClose;

  /// 우리 밴드 공연 카드를 누르면 그 공연 페이지로 간다. null이면 카드를 누를 수 없다.
  final ValueChanged<int>? onConcertTap;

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
    return Scaffold(
      appBar: AppTopBar(
        title: isMyBand ? '내 밴드' : '밴드 프로필',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        child: profile.when(
          loading: () => const LoadingView(),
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
                  inquiryAction: profile.isMyBand
                      ? null
                      : inquiryAction?.call(profile.bandId),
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
    required this.inquiryAction,
  });

  final BandProfile profile;
  final DateTime today;
  final Widget? inquiryAction;
  final ValueChanged<int>? onConcertTap;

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
            BandProfileHeader(profile: profile),
            ?inquiryAction,
            if (profile.intro.isNotEmpty)
              BandIntroSection(intro: profile.intro),
            // Figma대로 사진·영상은 다른 팀 프로필에만 있다 (디자이너 확인 중).
            if (!profile.isMyBand && profile.media.isNotEmpty)
              BandMediaSection(media: profile.media),
            if (profile.concerts.isNotEmpty)
              BandConcertsSection(
                concerts: profile.concerts,
                today: today,
                onConcertTap: onConcertTap,
              ),
            if (profile.members.isNotEmpty)
              BandMembersSection(profile: profile),
            if (profile.snsLinks.isNotEmpty)
              BandSnsSection(links: profile.snsLinks),
          ],
        ),
      ],
    );
  }
}

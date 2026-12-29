import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_profile.dart';
import '../providers/band_profile_providers.dart';
import 'band_concerts_section.dart';
import 'band_members_section.dart';
import 'band_profile_sections.dart';

/// 일반 프로필과 공연 참여 팀 화면이 같은 소개·미디어·공연·팀원·SNS를 사용한다.
class BandProfileContent extends StatelessWidget {
  const BandProfileContent({
    super.key,
    required this.profile,
    required this.today,
    this.onConcertTap,
    this.onMemberMenu,
    this.showInvite = true,
  });

  final BandProfile profile;
  final DateTime today;
  final ValueChanged<int>? onConcertTap;
  final ValueChanged<BandMember>? onMemberMenu;
  final bool showInvite;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x8,
      children: [
        if (profile.intro.isNotEmpty) BandIntroSection(intro: profile.intro),
        // 다른 팀은 사진·영상을 한 줄로 넘겨 보고, 내 밴드는 SNS 아래에 영상·사진을 나눠 보인다
        // (Figma 3104:48802).
        if (!profile.isMyBand && profile.media.isNotEmpty)
          BandMediaSection(media: profile.media),
        if (profile.concerts.isNotEmpty)
          BandConcertsSection(
            concerts: profile.concerts,
            today: today,
            onConcertTap: onConcertTap,
          ),
        if (profile.members.isNotEmpty)
          BandMembersSection(
            profile: profile,
            onMemberMenu: onMemberMenu,
            showInvite: showInvite,
          ),
        if (profile.snsLinks.isNotEmpty)
          BandSnsSection(links: profile.snsLinks),
        if (profile.isMyBand) ...[
          if (profile.media.whereType<BandVideo>().toList() case final videos
              when videos.isNotEmpty)
            BandVideosSection(videos: videos),
          if (profile.media.whereType<BandPhoto>().toList() case final photos
              when photos.isNotEmpty)
            BandPhotosSection(photos: photos),
        ],
      ],
    );
  }
}

/// 공연 참여 확인 후 불러오는 읽기 전용 프로필. 소개 조회가 실패해도 공연 정보와 문의는 유지된다.
class ReadOnlyBandProfileContent extends ConsumerWidget {
  const ReadOnlyBandProfileContent({
    super.key,
    required this.bandId,
    this.onConcertTap,
  });

  final int bandId;
  final ValueChanged<int>? onConcertTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = bandProfileProvider(bandId);
    final result = ref.watch(provider);
    return result.when(
      skipLoadingOnRefresh: false,
      loading: () => const LoadingView(),
      error: (_, _) => ErrorView(
        message: '밴드 상세 정보를 불러오지 못했어요.',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(provider),
      ),
      data: (profile) => profile == null
          ? const EmptyView(message: '밴드 상세 정보를 찾을 수 없어요.')
          : BandProfileContent(
              profile: profile,
              today: DateTime.now(),
              onConcertTap: onConcertTap,
              showInvite: false,
            ),
    );
  }
}

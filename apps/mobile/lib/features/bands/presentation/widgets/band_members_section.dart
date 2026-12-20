import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/band_profile.dart';
import 'band_profile_header.dart';
import 'band_profile_sections.dart';

/// Figma `팀원`(내 밴드 2216:137765, 팀원 없음 2216:137844, 다른 팀 2217:124090).
///
/// 제목은 Figma대로 내 밴드는 `팀원`, 다른 팀은 `팀원 N`이다.
/// 내 밴드에 나 말고 팀원이 없으면 초대 안내 상자와 `코드 공유하기` 링크를 보인다.
class BandMembersSection extends ConsumerWidget {
  const BandMembersSection({
    super.key,
    required this.profile,
    this.onMemberMenu,
    this.showInvite = true,
  });

  final BandProfile profile;
  final bool showInvite;

  /// 팀원 줄의 ⋯ (대표자 위임·내보내기). 대표자가 아니거나 처리 중이면 null이고, null이면 ⋯를 그리지 않는다.
  /// 내 밴드의 대표자가 아닌 줄에만 붙는다 (Figma).
  final ValueChanged<BandMember>? onMemberMenu;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final members = profile.members;
    final onMenu = profile.isMyBand ? onMemberMenu : null;
    return BandProfileSection(
      title: profile.isMyBand ? '팀원' : '팀원 ${members.length}',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2,
        children: [
          Padding(
            // Figma: 목록 위아래 10, 줄 사이 20.
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.x2_5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x5,
              children: [
                for (final member in members)
                  _MemberRow(
                    member: member,
                    onMenu: onMenu == null || member.isLeader
                        ? null
                        : () => onMenu(member),
                  ),
              ],
            ),
          ),
          if (showInvite && profile.isMyBand && members.length <= 1) ...[
            const _NoMembersMessage(),
            Center(
              child: Builder(
                builder: (linkContext) => TextButton(
                  onPressed: profile.inviteCode == null
                      ? null
                      : () => shareBandInviteCode(linkContext, ref, profile),
                  child: Text(
                    '코드 공유하기',
                    style: context.textStyles.body1Medium.copyWith(
                      color: context.colors.labelNormal,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 팀원 한 줄: 사진 60, 이름, 포지션 태그와 대표자 태그. [onMenu]가 있으면 오른쪽에 ⋯.
class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member, required this.onMenu});

  final BandMember member;
  final VoidCallback? onMenu;

  static const _avatarSize = 60.0; // Figma: 팀원 프로필 사진 지름

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final imageUrl = member.profileImageUrl;
    final menu = onMenu;
    return Row(
      spacing: AppSpacing.x3,
      children: [
        ClipOval(
          child: SizedBox.square(
            dimension: _avatarSize,
            child: ColoredBox(
              color: colors.fillStrong,
              child: imageUrl == null
                  ? null
                  : Image(
                      image: thumbnailImage(
                        context,
                        NetworkImage(imageUrl),
                        _avatarSize,
                      ),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.expand(),
                    ),
            ),
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x1_5,
            children: [
              Text(
                member.nickname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.title2SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
              Wrap(
                spacing: AppSpacing.x1_5,
                runSpacing: AppSpacing.x1_5,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final position in member.positions)
                    AppTag(label: position, size: AppTagSize.large),
                  if (member.isLeader)
                    const AppTag(label: '대표자', style: AppTagStyle.filled),
                ],
              ),
            ],
          ),
        ),
        if (menu != null)
          AppIconButton(
            icon: const AppIcon(AppIcons.more),
            tooltip: '${member.nickname} 관리',
            onPressed: menu,
          ),
      ],
    );
  }
}

/// Figma `Empty Members Message`. 회색 상자 안 굵은 안내와 작은 설명.
class _NoMembersMessage extends StatelessWidget {
  const _NoMembersMessage();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x5,
          vertical: AppSpacing.x6,
        ),
        child: Column(
          spacing: AppSpacing.x2_5,
          children: [
            Text(
              '아직 함께하는 팀원이 없어요',
              textAlign: TextAlign.center,
              style: textStyles.body1Bold.copyWith(color: colors.labelNormal),
            ),
            Text(
              '방 코드를 공유해서 팀원을 초대해 보세요.',
              textAlign: TextAlign.center,
              style: textStyles.caption1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

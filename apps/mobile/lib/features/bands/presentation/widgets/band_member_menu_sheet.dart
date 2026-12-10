import 'package:flutter/material.dart';

import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/app_member_header.dart';
import '../../models/band_profile.dart';

/// 팀원 더보기(⋯)에서 고른 일.
enum BandMemberAction { delegate, remove }

/// 팀원 더보기 시트 (Figma 1439:11648). 고른 일을 돌려주고, 닫으면 null이다.
/// 확인 팝업과 요청은 부른 화면이 한다.
Future<BandMemberAction?> showBandMemberMenuSheet(
  BuildContext context,
  BandMember member,
) => showAppBottomSheet<BandMemberAction>(
  context,
  builder: (context) => BandMemberMenuSheet(member: member),
);

class BandMemberMenuSheet extends StatelessWidget {
  const BandMemberMenuSheet({super.key, required this.member});

  final BandMember member;

  static const delegateKey = ValueKey('bandMemberMenu_delegate');
  static const removeKey = ValueKey('bandMemberMenu_remove');

  @override
  Widget build(BuildContext context) {
    final imageUrl = member.profileImageUrl;
    void choose(BandMemberAction action) => Navigator.of(context).pop(action);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppBottomSheetTokens.gap,
      children: [
        AppMemberHeader(
          name: member.nickname,
          tag: member.positions.isEmpty ? null : member.positions.join(', '),
          image: imageUrl == null ? null : NetworkImage(imageUrl),
        ),
        Column(
          spacing: AppListRowTokens.gap,
          children: [
            AppListRow(
              key: delegateKey,
              leading: const AppIcon(AppIcons.personSetting),
              title: '대표자로 변경하기',
              onTap: () => choose(BandMemberAction.delegate),
            ),
            AppListRow(
              key: removeKey,
              leading: const AppIcon(AppIcons.personOut),
              title: '내보내기',
              destructive: true,
              onTap: () => choose(BandMemberAction.remove),
            ),
          ],
        ),
        AppButton(
          label: '닫기',
          variant: AppButtonVariant.weak,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

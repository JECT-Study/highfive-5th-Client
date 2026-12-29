import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/show/show_meta_text.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/my_profile.dart';
import '../providers/profile_providers.dart';

/// 마이페이지 위쪽의 내 프로필 (Figma `ProfileSection`, 2216:138516). 라우터가 마이페이지에 넣는다.
/// 사진·닉네임 아래에 장르 한 줄, 포지션 한 줄을 점으로 나눠 보이고, 오른쪽 "수정하기"는 [onEdit].
///
/// 읽는 중에는 빈 사진 원만 그려 아래 탭이 밀리지 않게 한다. 프로필이 없으면 아무것도 그리지 않는다.
class MyProfileSection extends ConsumerWidget {
  const MyProfileSection({super.key, this.onEdit});

  /// 프로필 수정 화면을 연다. null이면 버튼이 꺼진다.
  final VoidCallback? onEdit;

  static const editButtonKey = ValueKey('myProfile_edit');
  static const retryKey = ValueKey('myProfile_retry');

  static const _avatarSize = 80.0; // Figma: Avatar 지름
  static const _editButtonWidth = 84.0; // Figma: Btn 폭

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(myProfileProvider);
    if (profile.hasError && !profile.isLoading) {
      return TextButton(
        key: retryKey,
        onPressed: () => ref.invalidate(myProfileProvider),
        child: const Text('내 프로필을 불러오지 못했어요. 다시 시도'),
      );
    }
    return switch (profile.value) {
      final loaded? => _Loaded(profile: loaded, onEdit: onEdit),
      null when profile.isLoading => const Align(
        alignment: Alignment.centerLeft,
        child: _Avatar(imageUrl: null),
      ),
      null => const SizedBox.shrink(),
    };
  }
}

class _Loaded extends StatelessWidget {
  const _Loaded({required this.profile, required this.onEdit});

  final MyProfile profile;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return Row(
      spacing: AppSpacing.x4,
      children: [
        _Avatar(imageUrl: profile.profileImageUrl),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.x1,
            children: [
              Text(
                profile.nickname,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.textStyles.title1Bold.copyWith(
                  color: context.colors.labelNormal,
                ),
              ),
              if (profile.genres.isNotEmpty) ShowMetaText(profile.genres),
              if (profile.positions.isNotEmpty) ShowMetaText(profile.positions),
            ],
          ),
        ),
        SizedBox(
          width: MyProfileSection._editButtonWidth,
          child: AppButton(
            key: MyProfileSection.editButtonKey,
            label: '수정하기',
            // QA: 잘 보이게 연두 채움 버튼 (Figma 3104:52046).
            size: AppButtonSize.small,
            onPressed: onEdit,
          ),
        ),
      ],
    );
  }
}

/// 프로필 사진. 없거나 못 받으면 회색 원.
class _Avatar extends StatelessWidget {
  const _Avatar({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final imageUrl = this.imageUrl;
    return ClipOval(
      child: SizedBox.square(
        dimension: MyProfileSection._avatarSize,
        child: ColoredBox(
          color: context.colors.fillStrong,
          child: imageUrl == null
              ? null
              : Image(
                  image: thumbnailImage(
                    context,
                    NetworkImage(imageUrl),
                    MyProfileSection._avatarSize,
                  ),
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) =>
                      const SizedBox.expand(),
                ),
        ),
      ),
    );
  }
}

import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/band_profile_form.dart';
import '../view_models/band_edit_view_model.dart';

/// Figma 1372:21851 맨 위: 대표 사진(지름 80) + 카메라 표시(30) + "사진 변경하기".
/// 새로 고른 사진([picked])이 있으면 그것을, 없으면 올린 사진([imageUrl])을 보인다.
class BandEditProfilePhoto extends StatelessWidget {
  const BandEditProfilePhoto({
    super.key,
    required this.imageUrl,
    required this.picked,
    required this.onTap,
  });

  final String? imageUrl;
  final PickedPhoto? picked;

  /// 사진 고르기. null이면 누를 수 없다 (저장 중·고르는 중).
  final VoidCallback? onTap;

  static const buttonKey = ValueKey('band_edit_profile_photo');

  static const _size = 80.0;
  static const _badgeSize = 30.0;
  static const _badgeIconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final placeholder = ColoredBox(color: colors.fillStrong);
    final image = switch ((picked, imageUrl)) {
      (final picked?, _) => Image.file(
        File(picked.path),
        fit: BoxFit.cover,
        // 임시 파일이 지워졌으면 빈 원으로 둔다.
        errorBuilder: (_, _, _) => placeholder,
      ),
      (null, final url?) => Image(
        image: thumbnailImage(context, NetworkImage(url), _size),
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => placeholder,
      ),
      (null, null) => placeholder,
    };
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '사진 변경하기',
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        key: buttonKey,
        onTap: onTap,
        child: Column(
          spacing: AppSpacing.x4,
          children: [
            SizedBox.square(
              dimension: _size,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipOval(
                    child: SizedBox.square(dimension: _size, child: image),
                  ),
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: _badgeSize,
                      height: _badgeSize,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colors.lineStrong,
                      ),
                      child: AppIcon(
                        AppIcons.camera,
                        size: _badgeIconSize,
                        color: onTap == null
                            ? colors.labelDisable
                            : colors.labelNormal,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '사진 변경하기',
              style: context.textStyles.caption1Medium.copyWith(
                color: onTap == null ? colors.labelDisable : colors.labelNormal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `SNS 링크 (선택)` (Figma 1681:11259). 줄마다 주소 입력칸과 ✕, 오른쪽 위 "+ 링크 추가".
///
/// 주소는 ViewModel이 들고, 이 위젯은 입력칸만 맞춰 둔다. 줄이 더해지거나 빠지면 입력칸을 다시 채운다.
class BandSnsUrlsSection extends StatefulWidget {
  const BandSnsUrlsSection({
    super.key,
    required this.urls,
    required this.onAdd,
    required this.onChanged,
    required this.onRemove,
  });

  final List<String> urls;

  /// "+ 링크 추가". null이면 꺼진다 (최대 개수·저장 중).
  final VoidCallback? onAdd;

  /// null이면 입력·지우기가 꺼진다.
  final void Function(int index, String value)? onChanged;
  final ValueChanged<int>? onRemove;

  static const addButtonKey = ValueKey('band_edit_sns_add');
  static ValueKey<String> fieldKey(int index) =>
      ValueKey('band_edit_sns_$index');
  static ValueKey<String> removeKey(int index) =>
      ValueKey('band_edit_sns_remove_$index');

  @override
  State<BandSnsUrlsSection> createState() => _BandSnsUrlsSectionState();
}

class _BandSnsUrlsSectionState extends State<BandSnsUrlsSection> {
  late List<TextEditingController> _controllers = _create(widget.urls);

  static List<TextEditingController> _create(List<String> urls) => [
    for (final url in urls) TextEditingController(text: url),
  ];

  @override
  void didUpdateWidget(BandSnsUrlsSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    final urls = widget.urls;
    // 입력 중이면 글자가 같다. 다르면 줄이 더해지거나 빠졌다.
    final inSync =
        urls.length == _controllers.length &&
        [
          for (final (i, controller) in _controllers.indexed)
            controller.text == urls[i],
        ].every((same) => same);
    if (inSync) return;
    for (final controller in _controllers) {
      controller.dispose();
    }
    _controllers = _create(urls);
  }

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  static bool _invalid(String value) =>
      value.trim().isNotEmpty && !isValidSnsUrl(value.trim());

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onChanged = widget.onChanged;
    final onRemove = widget.onRemove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppFormSectionTokens.gap,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'SNS 링크 (선택)',
                style: textStyles.title2SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
            TextButton.icon(
              key: BandSnsUrlsSection.addButtonKey,
              onPressed: widget.onAdd,
              icon: const AppIcon(AppIcons.add20),
              label: const Text('링크 추가'),
              style: TextButton.styleFrom(
                foregroundColor: colors.labelNormal,
                disabledForegroundColor: colors.labelDisable,
                textStyle: textStyles.body1Medium,
              ),
            ),
          ],
        ),
        for (final (i, controller) in _controllers.indexed)
          AppTextField(
            key: BandSnsUrlsSection.fieldKey(i),
            controller: controller,
            hintText: '링크를 붙여주세요.',
            enabled: onChanged != null,
            invalid: _invalid(controller.text),
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.done,
            onChanged: onChanged == null
                ? null
                : (value) => onChanged(i, value),
            suffix: AppIconButton(
              key: BandSnsUrlsSection.removeKey(i),
              icon: const AppIcon(AppIcons.close),
              tooltip: '링크 지우기',
              onPressed: onRemove == null ? null : () => onRemove(i),
            ),
          ),
        Text(
          _controllers.any((c) => _invalid(c.text))
              ? 'http:// 또는 https://로 시작하는 주소를 넣어 주세요.'
              : '링크는 최대 ${BandProfileForm.snsUrlMax}개까지 추가할 수 있어요.',
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
      ],
    );
  }
}

/// `사진 및 영상 (선택)` (Figma 1372:21956). 첫 칸은 사진 추가(개수 표시), 그 뒤로 사진과 ✕.
/// 영상 링크는 이 칸에 넣지 않는다 (화면에 자리가 없어 읽은 그대로 둔다).
class BandPhotosEditor extends StatelessWidget {
  const BandPhotosEditor({
    super.key,
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<BandEditPhoto> photos;

  /// 사진 추가. null이면 꺼진다 (최대 개수·저장 중).
  final VoidCallback? onAdd;

  /// ✕. null이면 지울 수 없다.
  final ValueChanged<int>? onRemove;

  static const addTileKey = ValueKey('band_edit_photo_add');
  static ValueKey<String> removeKey(int index) =>
      ValueKey('band_edit_photo_remove_$index');

  static const _tileSize = 66.0;
  static const _addIconSize = 20.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onRemove = this.onRemove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppFormSectionTokens.gap,
      children: [
        Text(
          '사진 및 영상 (선택)',
          style: textStyles.title2SemiBold.copyWith(color: colors.labelNormal),
        ),
        SizedBox(
          height: _tileSize,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: photos.length + 1,
            separatorBuilder: (_, _) => const SizedBox(width: AppSpacing.x2),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _AddTile(count: photos.length, onTap: onAdd);
              }
              final i = index - 1;
              return _PhotoTile(
                photo: photos[i],
                removeKey: removeKey(i),
                onRemove: onRemove == null ? null : () => onRemove(i),
              );
            },
          ),
        ),
        Text(
          '최대 ${BandProfileForm.photoMax}개까지 추가할 수 있어요.',
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.count, required this.onTap});

  final int count;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = onTap == null ? colors.labelDisable : colors.labelAlternative;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      side: BorderSide(color: colors.lineNormal),
    );
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: '사진 추가 $count/${BandProfileForm.photoMax}',
      excludeSemantics: true,
      onTap: onTap,
      child: Material(
        key: BandPhotosEditor.addTileKey,
        color: colors.backgroundNormal,
        shape: shape,
        child: InkWell(
          onTap: onTap,
          customBorder: shape,
          child: SizedBox.square(
            dimension: BandPhotosEditor._tileSize,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: AppSpacing.x1,
              children: [
                AppIcon(
                  AppIcons.camera,
                  size: BandPhotosEditor._addIconSize,
                  color: color,
                ),
                Text(
                  '$count/${BandProfileForm.photoMax}',
                  style: context.textStyles.caption1Regular.copyWith(
                    color: color,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({
    required this.photo,
    required this.removeKey,
    required this.onRemove,
  });

  final BandEditPhoto photo;
  final Key removeKey;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final placeholder = ColoredBox(color: colors.fillStrong);
    return SizedBox.square(
      dimension: BandPhotosEditor._tileSize,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: switch (photo) {
              SavedBandEditPhoto(:final url) => Image(
                image: thumbnailImage(
                  context,
                  NetworkImage(url),
                  BandPhotosEditor._tileSize,
                ),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
              PickedBandEditPhoto(:final photo) => Image.file(
                File(photo.path),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => placeholder,
              ),
            },
          ),
          if (onRemove case final onRemove?)
            Positioned(
              top: AppSpacing.x1,
              right: AppSpacing.x1,
              child: Semantics(
                button: true,
                label: '사진 지우기',
                excludeSemantics: true,
                onTap: onRemove,
                child: GestureDetector(
                  key: removeKey,
                  onTap: onRemove,
                  child: AppIcon(
                    AppIcons.deleteFill,
                    color: colors.labelNormal,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

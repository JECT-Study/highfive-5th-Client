import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_component_tokens.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/band_profile.dart';
import '../../models/band_profile_form.dart';
import '../view_models/band_edit_view_model.dart';

/// 밴드 프로필 수정의 `SNS 링크 (선택)` (Figma 2216:137061).
///
/// 줄마다 주소 입력칸과 ✕. 주소는 ViewModel이 들고, 이 위젯은 입력칸만 맞춰 둔다.
/// 지우기·되돌리기로 줄이 바뀌면 입력칸을 다시 채운다.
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
        [for (final c in _controllers) c.text].indexed
            .every((entry) => entry.$2 == urls[entry.$1]);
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
        for (final (i, controller) in _controllers.indexed) ...[
          AppTextField(
            key: BandSnsUrlsSection.fieldKey(i),
            controller: controller,
            hintText: '링크를 붙여주세요.',
            enabled: onChanged != null,
            invalid:
                controller.text.trim().isNotEmpty &&
                !isValidSnsUrl(controller.text.trim()),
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
        ],
        Text(
          _controllers.any(
                (c) =>
                    c.text.trim().isNotEmpty && !isValidSnsUrl(c.text.trim()),
              )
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

/// 밴드 프로필 수정의 `사진 및 영상 (선택)` (Figma 2216:137061).
///
/// 첫 칸은 사진 추가(개수 표시), 그 뒤로 올린 사진·영상과 ✕.
/// 밴드 업로드 용도가 서버에 없어 추가 칸은 지금 꺼져 있다 (docs/api/band-profile.md 8).
class BandMediaEditor extends StatelessWidget {
  const BandMediaEditor({
    super.key,
    required this.media,
    required this.onAdd,
    required this.onRemove,
  });

  final List<BandMedia> media;

  /// 사진 추가. null이면 꺼진다.
  final VoidCallback? onAdd;

  /// ✕. null이면 지울 수 없다.
  final ValueChanged<int>? onRemove;

  static const addTileKey = ValueKey('band_edit_media_add');
  static ValueKey<String> removeKey(int index) =>
      ValueKey('band_edit_media_remove_$index');

  static const _tileSize = 72.0; // Figma: 사진 칸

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
            itemCount: media.length + 1,
            separatorBuilder: (context, index) =>
                const SizedBox(width: AppSpacing.x2),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _AddTile(
                  count: media.length,
                  size: _tileSize,
                  onTap: onAdd,
                );
              }
              final i = index - 1;
              return _MediaTile(
                media: media[i],
                size: _tileSize,
                removeKey: removeKey(i),
                onRemove: onRemove == null ? null : () => onRemove(i),
              );
            },
          ),
        ),
        Text(
          '최대 ${BandProfileForm.mediaMax}개까지 추가할 수 있어요.',
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
      ],
    );
  }
}

class _AddTile extends StatelessWidget {
  const _AddTile({required this.count, required this.size, this.onTap});

  final int count;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = onTap == null ? colors.labelDisable : colors.labelAlternative;
    return Material(
      key: BandMediaEditor.addTileKey,
      color: colors.fillNormal,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: SizedBox.square(
          dimension: size,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            spacing: AppSpacing.x1,
            children: [
              AppIcon(AppIcons.camera, color: color),
              Text(
                '$count/${BandProfileForm.mediaMax}',
                style: context.textStyles.caption1Regular.copyWith(
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MediaTile extends StatelessWidget {
  const _MediaTile({
    required this.media,
    required this.size,
    required this.removeKey,
    this.onRemove,
  });

  final BandMedia media;
  final double size;
  final Key removeKey;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (imageUrl, isVideo) = switch (media) {
      BandPhoto(:final imageUrl) => (imageUrl, false),
      BandVideo(:final thumbnailUrl) => (thumbnailUrl, true),
    };
    return SizedBox.square(
      dimension: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: ColoredBox(
              color: colors.fillStrong,
              child: imageUrl == null
                  ? null
                  : Image.network(
                      imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                          const SizedBox.shrink(),
                    ),
            ),
          ),
          if (isVideo)
            Center(
              child: AppIcon(
                AppIcons.play,
                color: imageUrl == null
                    ? colors.labelNeutral
                    : colors.staticWhite,
              ),
            ),
          if (onRemove case final onRemove?)
            Positioned(
              top: AppSpacing.x1,
              right: AppSpacing.x1,
              child: Semantics(
                button: true,
                label: isVideo ? '영상 지우기' : '사진 지우기',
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

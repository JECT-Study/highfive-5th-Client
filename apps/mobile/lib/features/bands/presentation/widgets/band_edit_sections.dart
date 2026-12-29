import 'dart:io';

import 'package:flutter/material.dart';

import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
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

/// SNS와 영상은 별도 목록을 편집하되 같은 행 입력 동작을 쓴다.
class BandSnsUrlsSection extends StatelessWidget {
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
  Widget build(BuildContext context) => _BandUrlsSection(
    title: 'SNS 링크 (선택)',
    hint: '링크를 붙여주세요.',
    help: '밴드 SNS 계정 링크를 붙여 넣어 주세요. (최대 ${BandProfileForm.snsUrlMax}개)',
    limitNotice: 'SNS 링크는 ${BandProfileForm.snsUrlMax}개까지 추가할 수 있어요.',
    prefix: 'band_edit_sns',
    maxUrls: BandProfileForm.snsUrlMax,
    urls: urls,
    onAdd: onAdd,
    onChanged: onChanged,
    onRemove: onRemove,
  );
}

class BandVideoUrlsSection extends StatelessWidget {
  const BandVideoUrlsSection({
    super.key,
    required this.urls,
    required this.onAdd,
    required this.onChanged,
    required this.onRemove,
  });

  final List<String> urls;
  final VoidCallback? onAdd;
  final void Function(int index, String value)? onChanged;
  final ValueChanged<int>? onRemove;

  static const addButtonKey = ValueKey('band_edit_video_add');
  static ValueKey<String> fieldKey(int index) =>
      ValueKey('band_edit_video_$index');
  static ValueKey<String> removeKey(int index) =>
      ValueKey('band_edit_video_remove_$index');

  @override
  Widget build(BuildContext context) => _BandUrlsSection(
    title: '영상 링크 (선택)',
    hint: '링크를 붙여 넣어 주세요',
    help:
        '유튜브, 인스타그램 등에 올린 영상 링크가 있다면 붙여 넣어 주세요.\n'
        '비공개 영상은 다른 사람이 볼 수 없어요. (최대 ${BandProfileForm.videoUrlMax}개)',
    limitNotice: '영상 링크는 ${BandProfileForm.videoUrlMax}개까지 추가할 수 있어요.',
    prefix: 'band_edit_video',
    maxUrls: BandProfileForm.videoUrlMax,
    urls: urls,
    onAdd: onAdd,
    onChanged: onChanged,
    onRemove: onRemove,
  );
}

class _BandUrlsSection extends StatelessWidget {
  const _BandUrlsSection({
    required this.title,
    required this.hint,
    required this.help,
    required this.limitNotice,
    required this.prefix,
    required this.maxUrls,
    required this.urls,
    required this.onAdd,
    required this.onChanged,
    required this.onRemove,
  });

  final String title;
  final String hint;
  final String help;

  /// 최대 개수를 채우면 도움말 아래 연두 글자로 보인다 (Figma 3104:48620).
  final String limitNotice;
  final String prefix;
  final int maxUrls;
  final List<String> urls;
  final VoidCallback? onAdd;
  final void Function(int index, String value)? onChanged;
  final ValueChanged<int>? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final problems = [for (final url in urls) bandLinkProblem(url)];
    final excessRows = <int>{};
    var entered = 0;
    for (final (index, url) in urls.indexed) {
      if (url.trim().isNotEmpty && ++entered > maxUrls) {
        excessRows.add(index);
      }
    }
    final onChanged = this.onChanged;
    final onRemove = this.onRemove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                title,
                style: textStyles.title2SemiBold.copyWith(
                  color: colors.labelNormal,
                ),
              ),
            ),
            TextButton.icon(
              key: ValueKey('${prefix}_add'),
              onPressed: onAdd,
              icon: const AppIcon(AppIcons.add20),
              label: const Text('링크 추가'),
              style: TextButton.styleFrom(
                foregroundColor: colors.labelNormal,
                disabledForegroundColor: colors.labelDisable,
                textStyle: textStyles.body1Medium,
              ).copyWith(overlayColor: noPressOverlay),
            ),
          ],
        ),
        for (var i = 0; i < (urls.isEmpty ? 1 : urls.length); i++)
          Column(
            key: ValueKey('${prefix}_row_$i'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              _BandUrlField(
                fieldKey: ValueKey('${prefix}_$i'),
                removeKey: ValueKey('${prefix}_remove_$i'),
                value: urls.isEmpty ? '' : urls[i],
                hint: hint,
                invalid:
                    urls.isNotEmpty &&
                    (problems[i] != null || excessRows.contains(i)),
                onChanged: onChanged == null
                    ? null
                    : (value) => onChanged(i, value),
                onRemove: onRemove == null || urls.isEmpty
                    ? null
                    : () => onRemove(i),
              ),
              if ((urls.isEmpty ? null : problems[i]) case final problem?)
                Text(
                  switch (problem) {
                    BandLinkProblem.tooLong =>
                      '링크는 ${BandProfileForm.urlMaxLength}자(UTF-16 기준) 이하로 입력해 주세요.',
                    BandLinkProblem.invalidCharacters =>
                      '링크의 공백이나 보이지 않는 문자를 지워 주세요.',
                    BandLinkProblem.invalidScheme =>
                      'http:// 또는 https://로 시작하는 주소를 넣어 주세요.',
                    BandLinkProblem.invalidAddress =>
                      '도메인이 포함된 올바른 주소를 입력해 주세요.',
                  },
                  key: ValueKey('${prefix}_error_$i'),
                  style: textStyles.caption1Regular.copyWith(
                    color: colors.statusDestructive,
                  ),
                ),
            ],
          ),
        if (entered > maxUrls)
          Text(
            '링크가 $entered개예요. 최대 $maxUrls개까지 남겨 주세요.',
            key: ValueKey('${prefix}_limit_error'),
            style: textStyles.caption1Regular.copyWith(
              color: colors.statusDestructive,
            ),
          ),
        Text(
          help,
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
        if (entered == maxUrls)
          Text(
            limitNotice,
            key: ValueKey('${prefix}_limit_notice'),
            style: textStyles.caption1Regular.copyWith(
              color: colors.statusPositive,
            ),
          ),
      ],
    );
  }
}

/// 컨트롤러는 행의 수명 동안 유지한다. 형제 행이 삭제되면 새 값을 동기화하고,
/// 입력 중 같은 값으로 재빌드될 때는 선택·조합 영역을 건드리지 않는다.
class _BandUrlField extends StatefulWidget {
  const _BandUrlField({
    required this.fieldKey,
    required this.removeKey,
    required this.value,
    required this.hint,
    required this.invalid,
    required this.onChanged,
    required this.onRemove,
  });

  final Key fieldKey;
  final Key removeKey;
  final String value;
  final String hint;
  final bool invalid;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onRemove;

  @override
  State<_BandUrlField> createState() => _BandUrlFieldState();
}

class _BandUrlFieldState extends State<_BandUrlField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_BandUrlField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.value) {
      _controller.value = TextEditingValue(
        text: widget.value,
        selection: TextSelection.collapsed(offset: widget.value.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    key: widget.fieldKey,
    controller: _controller,
    hintText: widget.hint,
    enabled: widget.onChanged != null,
    invalid: widget.invalid,
    keyboardType: TextInputType.url,
    textInputAction: TextInputAction.done,
    onChanged: widget.onChanged,
    suffix: widget.onRemove == null
        ? null
        : AppIconButton(
            key: widget.removeKey,
            icon: const AppIcon(AppIcons.close),
            tooltip: '링크 지우기',
            onPressed: widget.onRemove,
          ),
  );
}

/// 사진만 편집한다. 첫 칸은 사진 추가(개수 표시), 그 뒤로 사진과 ✕.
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
  static const limitNoticeKey = ValueKey('band_edit_photo_limit_notice');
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
      spacing: AppSpacing.x2,
      children: [
        Text(
          '사진 (선택)',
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
          '최대 ${BandProfileForm.photoMax}장, 1장당 10MB까지 올릴 수 있어요.',
          style: textStyles.caption1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
        if (photos.length >= BandProfileForm.photoMax)
          Text(
            '사진은 ${BandProfileForm.photoMax}장까지 올릴 수 있어요.',
            key: limitNoticeKey,
            style: textStyles.caption1Regular.copyWith(
              color: colors.statusPositive,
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

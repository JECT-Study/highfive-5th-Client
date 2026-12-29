import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/photo_source_sheet.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../view_models/feed_post_form_view_model.dart';

/// 글쓰기·수정 폼 본문 (Figma 3479:118416·3479:114845 두 팀).
/// 제목 → 사진 → 공개 범위 → (두 팀 이상 + 우리 팀만) 어느 팀에 보일까요? → 공지로 올리기 → 내용 → 링크 첨부.
/// 파일 첨부는 없고 링크만 붙인다 (QA).
/// 공지는 참여 팀 누구나 올린다 (QA).
/// 입력은 [provider]의 ViewModel로 보낸다.
class FeedPostForm extends ConsumerStatefulWidget {
  const FeedPostForm({
    super.key,
    required this.provider,
    required this.myBands,
  });

  final NotifierProvider<FeedPostFormViewModel, FeedPostFormState> provider;

  /// 이 공연에 참여한 내 밴드.
  final List<FeedBand> myBands;

  static const noticeKey = ValueKey('feedPostForm_notice');
  static const titleKey = ValueKey('feedPostForm_title');
  static const bodyKey = ValueKey('feedPostForm_body');
  static const addPhotoKey = ValueKey('feedPostForm_addPhoto');
  static const addLinkKey = ValueKey('feedPostForm_addLink');
  static const addLinkRowKey = ValueKey('feedPostForm_addLinkRow');
  static const linkLimitKey = ValueKey('feedPostForm_linkLimit');
  static ValueKey<String> linkFieldKey(int index) =>
      ValueKey('feedPostForm_link_$index');
  static ValueKey<String> linkRemoveKey(int index) =>
      ValueKey('feedPostForm_link_remove_$index');
  static ValueKey<String> visibilityKey(FeedVisibility visibility) =>
      ValueKey('feedPostForm_visibility_${visibility.code}');
  static ValueKey<String> bandKey(int bandId) =>
      ValueKey('feedPostForm_band_$bandId');
  static ValueKey<String> errorKey(FeedPostField field) =>
      ValueKey('feedPostForm_${field.name}_error');

  @override
  ConsumerState<FeedPostForm> createState() => _FeedPostFormState();
}

class _FeedPostFormState extends ConsumerState<FeedPostForm> {
  late final FeedPostDraft _initial = ref.read(widget.provider).draft;
  late final _title = TextEditingController(text: _initial.title);
  late final _body = TextEditingController(text: _initial.body);

  static const _bodyMinHeight = 180.0; // Figma: 내용 칸

  /// 시트를 여는 중. 연타로 두 개 뜨지 않게 한다.
  bool _opening = false;

  /// "링크 첨부"를 눌러 링크 칸을 열었다. 이미 링크가 있는 글(수정)은 열어 둔다.
  late bool _linksOpen = _initial.linkUrls.isNotEmpty;

  /// 링크 칸을 연다. 줄이 없으면 빈 줄을 하나 붙인다.
  void _openLinks() {
    if (!_linksOpen) setState(() => _linksOpen = true);
    if (ref.read(widget.provider).draft.linkUrls.isEmpty) {
      ref.read(widget.provider.notifier).addLinkRow();
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _once(Future<void> Function() open) async {
    if (_opening) return;
    _opening = true;
    try {
      await open();
    } finally {
      _opening = false;
    }
  }

  Future<void> _addPhoto() => _once(_choosePhoto);

  Future<void> _choosePhoto() async {
    final source = await pickPhotoSource(context);
    if (source == null || !mounted) return;
    final problem = await ref.read(widget.provider.notifier).addPhoto(source);
    if (problem == null || !mounted) return;
    await showPhotoProblem(context, problem, retry: _choosePhoto);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final state = ref.watch(widget.provider);
    final viewModel = ref.read(widget.provider.notifier);
    final draft = state.draft;
    final enabled = !state.locked;

    Widget? error(FeedPostField field, String Function(FeedPostIssue) text) {
      final issue = state.issues[field];
      if (issue == null) return null;
      return Text(
        state.serverReasons[field] ?? text(issue),
        key: FeedPostForm.errorKey(field),
        style: textStyles.caption1Regular.copyWith(
          color: colors.statusDestructive,
        ),
      );
    }

    final titleError = error(
      FeedPostField.title,
      (issue) => issue == FeedPostIssue.tooLong
          ? '제목은 ${FeedPostDraft.titleMaxLength}자까지 쓸 수 있어요.'
          : '제목을 적어 주세요.',
    );
    final bodyError = error(
      FeedPostField.body,
      (issue) => issue == FeedPostIssue.tooLong
          ? '내용은 ${FeedPostDraft.bodyMaxLength}자까지 쓸 수 있어요.'
          : '내용을 적어 주세요.',
    );

    // 폼 칸이 많지 않아 한 번에 그린다. 키보드가 올라와도 아래 첨부까지 스크롤로 닿는다.
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x5,
        vertical: AppSpacing.x3,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Section(
            label: '제목*',
            children: [
              AppTextField(
                key: FeedPostForm.titleKey,
                controller: _title,
                hintText: '제목',
                enabled: enabled,
                invalid: state.issues.containsKey(FeedPostField.title),
                textInputAction: TextInputAction.next,
                onChanged: viewModel.setTitle,
              ),
              ?titleError,
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          _Section(
            label: '사진 (선택)',
            children: [
              _Photos(
                photos: [
                  for (final image in draft.images) NetworkImage(image.url),
                  for (final photo in state.newPhotos)
                    FileImage(File(photo.path)),
                ],
                onAdd: state.canAddPhoto ? _addPhoto : null,
                onRemove: enabled ? viewModel.removePhoto : null,
              ),
              ?error(FeedPostField.photos, (_) => '사진을 다시 골라 주세요.'),
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          _Section(
            label: '공개 범위*',
            children: [
              // Figma 3479:118416: 반씩 나눈 두 버튼, 고른 쪽만 연두.
              Row(
                spacing: AppSpacing.x2_5,
                children: [
                  for (final (visibility, label) in const [
                    (FeedVisibility.all, '전체 참여 팀'),
                    (FeedVisibility.team, '우리 팀만'),
                  ])
                    Expanded(
                      child: Semantics(
                        selected: draft.visibility == visibility,
                        child: AppButton(
                          key: FeedPostForm.visibilityKey(visibility),
                          label: label,
                          size: AppButtonSize.medium,
                          variant: draft.visibility == visibility
                              ? AppButtonVariant.fill
                              : AppButtonVariant.weak,
                          onPressed: enabled
                              ? () => viewModel.setVisibility(
                                  visibility,
                                  widget.myBands,
                                )
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
              ?error(FeedPostField.bands, (_) => '공개할 팀을 골라 주세요.'),
            ],
          ),
          if (draft.visibility == FeedVisibility.team &&
              widget.myBands.length > 1) ...[
            const SizedBox(height: AppSpacing.x3),
            _TeamPicker(
              bands: widget.myBands,
              selected: draft.bandIds,
              onToggle: enabled ? viewModel.toggleBand : null,
            ),
          ],
          const SizedBox(height: AppSpacing.x3),
          _NoticeSwitch(
            checked: draft.isNotice,
            onChanged: enabled ? viewModel.setNotice : null,
          ),
          const SizedBox(height: AppSpacing.x3),
          _Section(
            label: '내용',
            children: [
              AppTextArea(
                key: FeedPostForm.bodyKey,
                controller: _body,
                hintText:
                    '피드에 올릴 내용을 적어주세요.\n\n'
                    '리허설 순서, 준비물, 장비 공유처럼\n'
                    '참여 팀이 알아야 할 내용을 적으면 좋아요.',
                enabled: enabled,
                maxLength: FeedPostDraft.bodyMaxLength,
                // 이 높이에서 시작해 안내·글에 맞춰 늘어난다.
                minHeight: _bodyMinHeight,
                onChanged: viewModel.setBody,
              ),
              ?bodyError,
            ],
          ),
          const SizedBox(height: AppSpacing.x3),
          Align(
            alignment: Alignment.centerLeft,
            child: _AttachButton(
              key: FeedPostForm.addLinkKey,
              label: '링크 첨부',
              active: _linksOpen,
              onTap: enabled ? _openLinks : null,
            ),
          ),
          if (_linksOpen) ...[
            const SizedBox(height: AppSpacing.x3),
            _LinkSection(
              links: draft.linkUrls,
              onAdd:
                  enabled && draft.linkUrls.length < FeedPostDraft.linkMaxCount
                  ? viewModel.addLinkRow
                  : null,
              onChanged: enabled ? viewModel.changeLink : null,
              onRemove: enabled ? viewModel.removeLink : null,
            ),
          ],
          for (final (index, file) in draft.attachments.indexed) ...[
            const SizedBox(height: AppSpacing.x2),
            _AttachmentRow(
              key: ValueKey('feedPostForm_file_$index'),
              label: file.fileName,
              kind: '파일',
              onRemove: enabled
                  ? () => viewModel.removeAttachment(index)
                  : null,
            ),
          ],
          if (error(FeedPostField.files, (_) => '파일을 다시 확인해 주세요.')
              case final message?) ...[
            const SizedBox(height: AppSpacing.x1_5),
            message,
          ],
          if (error(FeedPostField.links, (_) => '링크를 다시 확인해 주세요.')
              case final message?) ...[
            const SizedBox(height: AppSpacing.x1_5),
            message,
          ],
        ],
      ),
    );
  }
}

/// 폼 한 칸: 위에 SemiBold 14 이름, 아래 입력 (Figma 3479:114965, 사이 8).
class _Section extends StatelessWidget {
  const _Section({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Text(
          label,
          style: context.textStyles.body1SemiBold.copyWith(
            color: context.colors.labelNormal,
          ),
        ),
        ...children,
      ],
    );
  }
}

/// 두 팀 이상에 속한 사람이 우리 팀만에서 보일 팀을 고르는 상자 (Figma 3479:114845). 여러 팀을 고를 수 있다.
class _TeamPicker extends StatelessWidget {
  const _TeamPicker({
    required this.bands,
    required this.selected,
    required this.onToggle,
  });

  final List<FeedBand> bands;
  final Set<int> selected;
  final ValueChanged<int>? onToggle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onToggle = this.onToggle;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.backgroundAlternative,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x3_5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x2,
          children: [
            Text(
              '어느 팀에 보일까요?',
              style: textStyles.body1SemiBold.copyWith(
                color: colors.labelNormal,
              ),
            ),
            Wrap(
              spacing: AppSpacing.x2,
              runSpacing: AppSpacing.x2,
              children: [
                for (final band in bands)
                  AppChip(
                    key: FeedPostForm.bandKey(band.bandId),
                    label: band.name,
                    selected: selected.contains(band.bandId),
                    onTap: onToggle == null
                        ? null
                        : () => onToggle(band.bandId),
                  ),
              ],
            ),
            Text(
              bands.length == 2
                  ? '둘 다 고르면 두 팀 모두에게 보여요.'
                  : '여러 팀을 고르면 고른 팀 모두에게 보여요.',
              style: textStyles.caption1Medium.copyWith(
                color: colors.labelNeutral,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 공지로 올리기 상자 (Figma 3479:114965).
class _NoticeSwitch extends StatelessWidget {
  const _NoticeSwitch({required this.checked, required this.onChanged});

  final bool checked;
  final ValueChanged<bool>? onChanged;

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
        padding: const EdgeInsets.all(AppSpacing.x3_5),
        child: Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1,
                children: [
                  Text(
                    '공지로 올리기',
                    style: textStyles.body1SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  Text(
                    '피드 위에 고정되고 참여 팀 모두에게 알림이 가요.',
                    style: textStyles.caption1Medium.copyWith(
                      color: colors.labelNeutral,
                    ),
                  ),
                ],
              ),
            ),
            AppToggle(
              key: FeedPostForm.noticeKey,
              checked: checked,
              onChanged: onChanged,
              semanticLabel: '공지로 올리기',
            ),
          ],
        ),
      ),
    );
  }
}

/// 사진 추가 칸(회색, `+ n/10`)과 글에 붙은 사진. 첫 사진은 어둡게 덮고 가운데 "대표", 오른쪽 위 ✕로 뺀다
/// (Figma 3479:114845).
class _Photos extends StatelessWidget {
  const _Photos({
    required this.photos,
    required this.onAdd,
    required this.onRemove,
  });

  final List<ImageProvider> photos;
  final VoidCallback? onAdd;
  final ValueChanged<int>? onRemove;

  static const _size = 72.0; // Figma: 사진 칸

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return SizedBox(
      height: _size + AppSpacing.x1_5,
      child: ListView(
        scrollDirection: Axis.horizontal,
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: AppSpacing.x1_5),
            child: Semantics(
              button: true,
              label: '사진 추가',
              child: Material(
                color: colors.fillStrong,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  key: FeedPostForm.addPhotoKey,
                  onTap: onAdd,
                  child: SizedBox.square(
                    dimension: _size,
                    child: Center(
                      child: Text(
                        '+  ${photos.length}/${FeedPostDraft.photoMaxCount}',
                        style: textStyles.caption1Medium.copyWith(
                          color: colors.labelNeutral,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          for (final (index, photo) in photos.indexed)
            Padding(
              key: ValueKey('feedPostForm_photo_$index'),
              padding: const EdgeInsets.only(
                left: AppSpacing.x2,
                top: AppSpacing.x1_5,
                right: AppSpacing.x1_5,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Container(
                      width: _size,
                      height: _size,
                      color: colors.fillStrong,
                      child: Image(
                        image: thumbnailImage(context, photo, _size),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const SizedBox(),
                      ),
                    ),
                  ),
                  if (index == 0)
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: ColoredBox(
                          color: colors.materialDimmer,
                          child: Center(
                            child: Text(
                              '대표',
                              style: textStyles.caption1SemiBold.copyWith(
                                color: colors.labelNormal,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    top: -AppSpacing.x1_5,
                    right: -AppSpacing.x1_5,
                    child: Semantics(
                      button: true,
                      label: '사진 빼기',
                      child: GestureDetector(
                        onTap: switch (onRemove) {
                          final remove? => () => remove(index),
                          null => null,
                        },
                        child: const AppIcon(AppIcons.closeCircle, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 링크 첨부 버튼 (Figma 3479:118416: 알약, 아이콘 없음). 링크 칸을 열었으면([active]) 연두다.
class _AttachButton extends StatelessWidget {
  const _AttachButton({
    super.key,
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = switch ((onTap, active)) {
      (null, _) => colors.labelDisable,
      (_, true) => colors.actionForeground,
      (_, false) => colors.labelNormal,
    };
    return Material(
      color: active ? colors.actionFill : colors.fillStrong,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2,
          ),
          child: Text(
            label,
            // Figma SemiBold 13 → 단계에 있는 Caption/1(SB) 12.
            style: context.textStyles.caption1SemiBold.copyWith(color: color),
          ),
        ),
      ),
    );
  }
}

/// 붙인 링크 한 줄: 주소, 종류(링크), 빼기 버튼.
class _AttachmentRow extends StatelessWidget {
  const _AttachmentRow({
    super.key,
    required this.label,
    required this.kind,
    required this.onRemove,
  });

  final String label;
  final String kind;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: colors.lineNeutral),
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.x3_5),
        child: Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textStyles.caption1Regular.copyWith(
                  color: colors.labelNeutral,
                ),
              ),
            ),
            Text(
              kind,
              style: textStyles.tag2.copyWith(color: colors.labelAlternative),
            ),
            AppIconButton(
              icon: AppIcon(
                AppIcons.deleteFill,
                size: 20,
                color: colors.labelAssistive,
              ),
              tooltip: '$kind 빼기',
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}

/// 링크 칸 (Figma 3479:118416): "링크 · + 링크 추가" 머리줄, 지울 수 있는 입력 줄, 최대 개수면 연두 안내.
class _LinkSection extends StatelessWidget {
  const _LinkSection({
    required this.links,
    required this.onAdd,
    required this.onChanged,
    required this.onRemove,
  });

  final List<String> links;

  /// "+ 링크 추가". null이면 흐려진다 (최대 개수·올리는 중).
  final VoidCallback? onAdd;
  final void Function(int index, String value)? onChanged;
  final ValueChanged<int>? onRemove;

  static const _disabledOpacity = 0.4; // Figma: 최대 개수일 때 링크 추가

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onChanged = this.onChanged;
    final onRemove = this.onRemove;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x1),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '링크',
                  style: textStyles.title2SemiBold.copyWith(
                    color: colors.labelNormal,
                  ),
                ),
              ),
              Opacity(
                opacity: onAdd == null ? _disabledOpacity : 1,
                child: InkWell(
                  key: FeedPostForm.addLinkRowKey,
                  onTap: onAdd,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.x0_5,
                    children: [
                      AppIcon(
                        AppIcons.add20,
                        size: 16,
                        color: colors.labelNormal,
                      ),
                      Text(
                        '링크 추가',
                        style: textStyles.body1SemiBold.copyWith(
                          color: colors.labelNormal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        for (final (index, url) in links.indexed)
          _LinkField(
            key: FeedPostForm.linkFieldKey(index),
            removeKey: FeedPostForm.linkRemoveKey(index),
            value: url,
            onChanged: onChanged == null
                ? null
                : (value) => onChanged(index, value),
            onRemove: onRemove == null ? null : () => onRemove(index),
          ),
        if (links.length >= FeedPostDraft.linkMaxCount)
          Text(
            '링크는 ${FeedPostDraft.linkMaxCount}개까지 추가할 수 있어요.',
            key: FeedPostForm.linkLimitKey,
            style: textStyles.body1Medium.copyWith(
              color: colors.statusPositive,
            ),
          ),
      ],
    );
  }
}

/// 링크 한 줄. 컨트롤러는 줄의 수명 동안 유지하고, 다른 줄이 지워져 값이 바뀌면 맞춘다.
class _LinkField extends StatefulWidget {
  const _LinkField({
    super.key,
    required this.removeKey,
    required this.value,
    required this.onChanged,
    required this.onRemove,
  });

  final Key removeKey;
  final String value;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onRemove;

  @override
  State<_LinkField> createState() => _LinkFieldState();
}

class _LinkFieldState extends State<_LinkField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void didUpdateWidget(_LinkField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.value) _controller.text = widget.value;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppTextField(
    controller: _controller,
    hintText: 'https://',
    enabled: widget.onChanged != null,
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

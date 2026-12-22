import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/photo_source_sheet.dart';
import '../../../../shared/widgets/thumbnail_image.dart';
import '../../models/feed_post.dart';
import '../../models/feed_post_draft.dart';
import '../view_models/feed_post_form_view_model.dart';

/// 글쓰기·수정 폼 본문 (Figma 1372:9660 대표자용·1372:9727 팀원용).
/// 공지로 올리기 → 공개 대상 → 제목 → 내용 → 사진 → 첨부. 입력은 [provider]의 ViewModel로 보낸다.
class FeedPostForm extends ConsumerStatefulWidget {
  const FeedPostForm({
    super.key,
    required this.provider,
    required this.isHostLeader,
    required this.myBands,
  });

  final NotifierProvider<FeedPostFormViewModel, FeedPostFormState> provider;

  /// 공연 대표자만 공지 스위치를 본다.
  final bool isHostLeader;

  /// 이 공연에 참여한 내 밴드.
  final List<FeedBand> myBands;

  static const noticeKey = ValueKey('feedPostForm_notice');
  static const titleKey = ValueKey('feedPostForm_title');
  static const bodyKey = ValueKey('feedPostForm_body');
  static const addPhotoKey = ValueKey('feedPostForm_addPhoto');
  static const addLinkKey = ValueKey('feedPostForm_addLink');
  static const addFileKey = ValueKey('feedPostForm_addFile');
  static ValueKey<String> visibilityKey(FeedVisibility visibility) =>
      ValueKey('feedPostForm_visibility_${visibility.code}');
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

  Future<void> _addLink() => _once(() async {
    final link = await showAppBottomSheet<String>(
      context,
      scrollable: true,
      builder: (_) => const _LinkSheet(),
    );
    if (link == null || !mounted) return;
    ref.read(widget.provider.notifier).addLink(link);
  });

  /// 파일 고르기 패키지가 아직 없어 안내만 한다 (docs/api/concert-feed.md).
  void _addFile() => showAppToast(context, '파일 첨부는 준비 중이에요. 지금은 링크로 공유해 주세요.');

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

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x4,
        AppSpacing.x5,
        AppSpacing.x8,
      ),
      children: [
        if (widget.isHostLeader) ...[
          _NoticeSwitch(
            checked: draft.isNotice,
            onChanged: enabled ? viewModel.setNotice : null,
          ),
          const SizedBox(height: AppSpacing.x5),
        ],
        AppFormSection(
          title: '공개 대상',
          children: [
            Row(
              spacing: AppSpacing.x2,
              children: [
                for (final (visibility, label) in const [
                  (FeedVisibility.all, '전체 참여 팀'),
                  (FeedVisibility.team, '우리 팀만'),
                ])
                  AppChip(
                    key: FeedPostForm.visibilityKey(visibility),
                    label: label,
                    selected: draft.visibility == visibility,
                    onTap: enabled
                        ? () => viewModel.setVisibility(
                            visibility,
                            widget.myBands,
                          )
                        : null,
                  ),
              ],
            ),
            if (draft.visibility == FeedVisibility.team &&
                widget.myBands.length > 1)
              Text(
                '${[for (final band in widget.myBands)
                  if (draft.bandIds.contains(band.bandId)) band.name].join(', ')}에 보여요',
                style: textStyles.caption1Regular.copyWith(
                  color: colors.labelAlternative,
                ),
              ),
            ?error(FeedPostField.bands, (_) => '공개할 팀을 골라 주세요.'),
          ],
        ),
        const SizedBox(height: AppSpacing.x5),
        AppTextField(
          key: FeedPostForm.titleKey,
          controller: _title,
          hintText: '제목',
          enabled: enabled,
          invalid: state.issues.containsKey(FeedPostField.title),
          textInputAction: TextInputAction.next,
          onChanged: viewModel.setTitle,
        ),
        if (error(
              FeedPostField.title,
              (issue) => issue == FeedPostIssue.tooLong
                  ? '제목은 ${FeedPostDraft.titleMaxLength}자까지 쓸 수 있어요.'
                  : '제목을 적어 주세요.',
            )
            case final message?) ...[
          const SizedBox(height: AppSpacing.x1_5),
          message,
        ],
        const SizedBox(height: AppSpacing.x2_5),
        AppTextArea(
          key: FeedPostForm.bodyKey,
          controller: _body,
          hintText:
              '피드에 올릴 내용을 적어주세요.\n\n'
              '리허설 순서, 준비물, 장비 공유처럼\n'
              '참여 팀이 알아야 할 내용을 적으면 좋아요.',
          enabled: enabled,
          maxLength: FeedPostDraft.bodyMaxLength,
          // Figma 1372:9660 내용 칸 높이에서 시작해 안내·글에 맞춰 늘어난다.
          minHeight: _bodyMinHeight,
          onChanged: viewModel.setBody,
        ),
        if (error(
              FeedPostField.body,
              (issue) => issue == FeedPostIssue.tooLong
                  ? '내용은 ${FeedPostDraft.bodyMaxLength}자까지 쓸 수 있어요.'
                  : '내용을 적어 주세요.',
            )
            case final message?) ...[
          const SizedBox(height: AppSpacing.x1_5),
          message,
        ],
        const SizedBox(height: AppSpacing.x6),
        AppFormSection(
          title: '사진',
          hint: '최대 ${FeedPostDraft.photoMaxCount}장',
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
        const SizedBox(height: AppSpacing.x6),
        AppFormSection(
          title: '첨부',
          children: [
            Row(
              spacing: AppSpacing.x2,
              children: [
                _AttachButton(
                  key: FeedPostForm.addLinkKey,
                  icon: AppIcons.link,
                  label: '링크 첨부',
                  onTap:
                      enabled &&
                          draft.linkUrls.length < FeedPostDraft.linkMaxCount
                      ? _addLink
                      : null,
                ),
                _AttachButton(
                  key: FeedPostForm.addFileKey,
                  icon: AppIcons.clip,
                  label: '파일 첨부',
                  onTap: enabled ? _addFile : null,
                ),
              ],
            ),
            for (final (index, file) in draft.attachments.indexed)
              _AttachmentRow(
                key: ValueKey('feedPostForm_file_$index'),
                label: file.fileName,
                kind: '파일',
                onRemove: enabled
                    ? () => viewModel.removeAttachment(index)
                    : null,
              ),
            ?error(FeedPostField.files, (_) => '파일을 다시 확인해 주세요.'),
            for (final (index, url) in draft.linkUrls.indexed)
              _AttachmentRow(
                key: ValueKey('feedPostForm_link_$index'),
                label: url,
                kind: '링크',
                onRemove: enabled ? () => viewModel.removeLink(index) : null,
              ),
            ?error(FeedPostField.links, (_) => '링크를 다시 확인해 주세요.'),
          ],
        ),
      ],
    );
  }
}

/// 공지로 올리기 상자 (Figma 1372:9660 위쪽 회색 상자).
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
        color: colors.fillAlternative,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.x4,
          vertical: AppSpacing.x3_5,
        ),
        child: Row(
          spacing: AppSpacing.x3,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1,
                children: [
                  Text(
                    '공지로 올리기',
                    style: textStyles.body1Bold.copyWith(
                      color: colors.labelStrong,
                    ),
                  ),
                  Text(
                    '피드 위에 고정되고 참여 팀 모두에게 알림이 가요.',
                    style: textStyles.tag1.copyWith(
                      color: colors.labelAlternative,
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

/// 사진 추가 칸(점선, n/10)과 글에 붙은 사진. 첫 사진에 "대표" 표시, 오른쪽 위 ✕로 뺀다.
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
              child: InkWell(
                key: FeedPostForm.addPhotoKey,
                onTap: onAdd,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: CustomPaint(
                  painter: _DashedBorderPainter(color: colors.lineStrong),
                  child: SizedBox.square(
                    dimension: _size,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: AppSpacing.x0_5,
                      children: [
                        AppIcon(
                          AppIcons.add20,
                          size: 20,
                          color: colors.labelNeutral,
                        ),
                        Text(
                          '${photos.length}/${FeedPostDraft.photoMaxCount}',
                          style: textStyles.tag2.copyWith(
                            color: colors.labelAlternative,
                          ),
                        ),
                      ],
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
                    Positioned(
                      left: 0,
                      bottom: 0,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.gray800,
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(AppRadius.sm),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.x1_5,
                            vertical: AppSpacing.x0_5,
                          ),
                          child: Text(
                            '대표',
                            style: textStyles.tag2.copyWith(
                              color: colors.staticWhite,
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

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Offset.zero & size,
          const Radius.circular(AppRadius.md),
        ),
      );
    const dash = 4.0;
    const gap = 3.0;
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        canvas.drawPath(metric.extractPath(distance, distance + dash), paint);
        distance += dash + gap;
      }
    }
  }

  @override
  bool shouldRepaint(_DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 링크·파일 첨부 버튼 (Figma `Tag`: 회색 바탕, 아이콘 16 + 글자).
class _AttachButton extends StatelessWidget {
  const _AttachButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AppIcons icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final color = onTap == null ? colors.labelDisable : colors.labelStrong;
    return Material(
      color: colors.fillAlternative,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2_5,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: AppSpacing.x1_5,
            children: [
              AppIcon(icon, size: 16, color: color),
              Text(
                label,
                style: context.textStyles.body1Regular.copyWith(color: color),
              ),
            ],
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

/// 링크 주소를 받는 시트. 붙이면 주소를, 닫으면 null을 돌려준다.
class _LinkSheet extends StatefulWidget {
  const _LinkSheet();

  @override
  State<_LinkSheet> createState() => _LinkSheetState();
}

class _LinkSheetState extends State<_LinkSheet> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final link = _controller.text.trim();
    if (link.isEmpty) return;
    Navigator.of(context).pop(link);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        const AppModalHeader(title: '링크 첨부'),
        AppTextField(
          key: const ValueKey('feedPostForm_linkInput'),
          controller: _controller,
          hintText: 'https://',
          keyboardType: TextInputType.url,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _submit(),
        ),
        ValueListenableBuilder(
          valueListenable: _controller,
          builder: (context, value, _) => AppButton(
            key: const ValueKey('feedPostForm_linkSubmit'),
            label: '첨부하기',
            onPressed: value.text.trim().isEmpty ? null : _submit,
          ),
        ),
      ],
    );
  }
}

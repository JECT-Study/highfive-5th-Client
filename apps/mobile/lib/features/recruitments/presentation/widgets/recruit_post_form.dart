import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/utils/date_format.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_chip_group.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../models/recruit_post_draft.dart';
import '../../models/recruit_post_failure.dart';
import '../../models/recruit_post_options.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_form_view_model.dart';
import 'recruit_deadline_sheet.dart';

/// 공고 작성·수정 폼 (Figma `모집 공고작성` 1760:8662). 입력은 [provider]의 ViewModel로 보내고,
/// 저장하면 [onSaved], 공연·공고가 없어졌다는 등 더 진행할 수 없으면 안내 뒤 [onClose]를 부른다.
class RecruitPostForm extends ConsumerStatefulWidget {
  const RecruitPostForm({
    super.key,
    required this.provider,
    required this.performDate,
    required this.submitLabel,
    required this.onClose,
    required this.onSaved,
  });

  final NotifierProvider<RecruitPostFormViewModel, RecruitPostFormState>
  provider;

  /// 공연 날짜. 미정이면 null이고, 마감일 상한을 보지 않는다.
  final DateTime? performDate;

  /// 아래 버튼 글자 (공고 올리기 · 수정 완료).
  final String submitLabel;
  final VoidCallback onClose;
  final ValueChanged<int> onSaved;

  static const submitKey = ValueKey('recruitPostForm_submit');
  static const deadlineKey = ValueKey('recruitPostForm_deadline');
  static const descriptionKey = ValueKey('recruitPostForm_description');
  static ValueKey<String> careerKey(RecruitCareerLevel level) =>
      ValueKey('recruitPostForm_career_${level.code}');
  static ValueKey<String> teamTypeKey(RecruitTeamType type) =>
      ValueKey('recruitPostForm_teamType_${type.code}');
  static ValueKey<String> errorKey(RecruitPostField field) =>
      ValueKey('recruitPostForm_${field.name}_error');

  @override
  ConsumerState<RecruitPostForm> createState() => _RecruitPostFormState();
}

class _RecruitPostFormState extends ConsumerState<RecruitPostForm> {
  late final RecruitPostDraft _initial = ref.read(widget.provider).draft;
  late final _deadline = TextEditingController(
    text: switch (_initial.deadline) {
      final date? => _dateLabel(date),
      null => '',
    },
  );
  late final _description = TextEditingController(text: _initial.description);

  static const _descriptionMinHeight = 100.0; // Figma: 공고 소개 칸

  /// 달력 시트를 여는 중. 연타로 시트가 두 개 뜨지 않게 한다.
  bool _picking = false;

  @override
  void dispose() {
    _deadline.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pickDeadline() async {
    if (_picking) return;
    _picking = true;
    final picked = await showRecruitDeadlineSheet(
      context,
      today: ref.read(recruitPostTodayProvider)(),
      lastDate: widget.performDate,
      initialDate: ref.read(widget.provider).draft.deadline,
    );
    _picking = false;
    if (picked == null || !mounted) return;
    ref.read(widget.provider.notifier).setDeadline(picked);
    _deadline.text = _dateLabel(picked);
  }

  Future<void> _failed(RecruitPostFailureReason reason) async {
    final notice = switch (reason) {
      // 입력칸 아래에 안내한다. 서버가 어느 칸인지 알려 주지 않았으면 일반 안내를 띄운다.
      RecruitPostFailureReason.invalid => null,
      RecruitPostFailureReason.alreadyExists => (
        title: '이미 모집 공고가 있어요',
        message: '공연 페이지에서 올라간 공고를 확인해 주세요.',
        leave: true,
      ),
      RecruitPostFailureReason.postMissing => (
        title: '공고를 찾을 수 없어요',
        message: '이미 삭제된 공고일 수 있어요.',
        leave: true,
      ),
      RecruitPostFailureReason.postClosed => (
        title: '마감된 공고예요',
        message: '마감된 공고는 수정할 수 없어요.',
        leave: true,
      ),
      RecruitPostFailureReason.concertMissing => (
        title: '공연을 찾을 수 없어요',
        message: '삭제됐거나 주소가 바뀌었을 수 있어요.',
        leave: true,
      ),
      RecruitPostFailureReason.concertEnded => (
        title: '이미 지난 공연이에요',
        message: '지난 공연에는 모집 공고를 올릴 수 없어요.',
        leave: true,
      ),
      RecruitPostFailureReason.forbidden => (
        title: '공고를 저장할 수 없어요',
        message: '주최 팀 대표자만 모집 공고를 올리고 고칠 수 있어요.',
        leave: true,
      ),
      RecruitPostFailureReason.failed => (
        title: '공고를 저장하지 못했어요',
        message: '입력한 내용은 그대로 있어요. 잠시 후 다시 시도해 주세요.',
        leave: false,
      ),
    };
    final viewModel = ref.read(widget.provider.notifier);
    if (notice == null) {
      viewModel.dismissFailure();
      return;
    }
    await showAppDialog(
      context,
      title: notice.title,
      message: notice.message,
      confirmLabel: notice.leave ? '공연 페이지로' : '확인',
    );
    if (!mounted) return;
    viewModel.dismissFailure();
    if (notice.leave) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    ref.listen(provider, (previous, next) {
      if (previous?.recruitPostId == null && next.recruitPostId != null) {
        widget.onSaved(next.recruitPostId!);
      } else if (previous?.failure == null && next.failure != null) {
        _failed(next.failure!);
      }
    });
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    final colors = context.colors;
    final textStyles = context.textStyles;
    final draft = state.draft;
    final locked = state.locked;

    Widget? error(RecruitPostField field) {
      final issue = state.issues[field];
      if (issue == null) return null;
      return Text(
        state.serverReasons[field] ?? _issueText(field, issue),
        key: RecruitPostForm.errorKey(field),
        style: textStyles.caption1Regular.copyWith(
          color: colors.statusDestructive,
        ),
      );
    }

    Widget heading(String title, {required EdgeInsets padding}) => Padding(
      padding: padding,
      child: Text(
        title,
        style: textStyles.title2SemiBold.copyWith(color: colors.labelNormal),
      ),
    );

    Widget field(List<Widget?> children, {double bottom = AppSpacing.x3}) =>
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x3,
            AppSpacing.x5,
            bottom,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [...children.nonNulls],
          ),
        );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Figma: 구역 제목 좌우 20, 위아래 6.
                heading(
                  '모집 정보',
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.x5,
                    vertical: AppSpacing.x1_5,
                  ),
                ),
                field([
                  _ChipGroup(
                    title: '연주 경력은 어느 정도면 좋을까요?',
                    options: RecruitCareerLevel.values,
                    label: (level) => level.label,
                    chipKey: RecruitPostForm.careerKey,
                    selected: {?draft.careerLevel},
                    onTap: locked ? null : viewModel.selectCareerLevel,
                  ),
                  error(RecruitPostField.careerLevel),
                ]),
                field([
                  _ChipGroup(
                    title: '어떤 팀이면 좋을까요?',
                    options: RecruitTeamType.values,
                    label: (type) => type.label,
                    chipKey: RecruitPostForm.teamTypeKey,
                    selected: draft.teamTypes,
                    onTap: locked ? null : viewModel.toggleTeamType,
                  ),
                  error(RecruitPostField.teamTypes),
                ]),
                // Figma: 마감일 칸 아래 32를 띄우고 회색 구분선.
                field(bottom: AppSpacing.x8, [
                  Text(
                    '공고 마감일',
                    style: textStyles.body1SemiBold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  AppTextField(
                    key: RecruitPostForm.deadlineKey,
                    controller: _deadline,
                    readOnly: true,
                    enabled: !locked,
                    invalid: state.issues.containsKey(
                      RecruitPostField.deadline,
                    ),
                    hintText: '날짜를 골라 주세요',
                    onTap: _pickDeadline,
                    suffix: AppIcon(
                      AppIcons.calendar,
                      color: colors.labelAlternative,
                    ),
                  ),
                  error(RecruitPostField.deadline),
                ]),
                ColoredBox(
                  color: colors.lineAlternative,
                  child: const SizedBox(height: AppSpacing.x2_5),
                ),
                heading(
                  '공고 소개',
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x6,
                    AppSpacing.x5,
                    AppSpacing.x1_5,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x1_5,
                    AppSpacing.x5,
                    AppSpacing.x5,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x2,
                    children: [
                      AppTextArea(
                        key: RecruitPostForm.descriptionKey,
                        controller: _description,
                        enabled: !locked,
                        maxLength: RecruitPostDraft.descriptionMaxLength,
                        hintText: '어떤 공연을 만들고 싶은지, 함께할 팀에게 하고 싶은 말을 적어주세요.',
                        // 이 높이에서 시작해 글이 길어지면 아래로 늘어난다. 화면은 바깥에서 스크롤한다.
                        minHeight: _descriptionMinHeight,
                        onChanged: viewModel.setDescription,
                      ),
                      ?error(RecruitPostField.description),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x5,
            AppSpacing.x2_5,
            AppSpacing.x5,
            AppSpacing.x5,
          ),
          child: SizedBox(
            width: double.infinity,
            child: AppButton(
              key: RecruitPostForm.submitKey,
              label: widget.submitLabel,
              loading: state.submitting,
              onPressed: locked
                  ? null
                  : () => viewModel.submit(performDate: widget.performDate),
            ),
          ),
        ),
      ],
    );
  }
}

/// Figma `Chipwarp`: 제목 + 줄바꿈하는 칩. [AppChipGroup]과 같은 모양이고, 선택지를 enum 값으로
/// 주고받으며 칩마다 테스트용 키를 단다.
class _ChipGroup<T> extends StatelessWidget {
  const _ChipGroup({
    super.key,
    required this.title,
    required this.options,
    required this.label,
    required this.chipKey,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final List<T> options;
  final String Function(T) label;
  final Key Function(T) chipKey;
  final Set<T> selected;
  final ValueChanged<T>? onTap;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x2,
      children: [
        Text(
          title,
          style: context.textStyles.body1SemiBold.copyWith(
            color: context.colors.labelNormal,
          ),
        ),
        Wrap(
          spacing: AppSpacing.x2,
          runSpacing: AppSpacing.x2,
          children: [
            for (final option in options)
              AppChip(
                key: chipKey(option),
                label: label(option),
                selected: selected.contains(option),
                onTap: onTap == null ? null : () => onTap(option),
              ),
          ],
        ),
      ],
    );
  }
}

/// `2026-12-01`처럼 보낸 값과 같은 날짜를 `2026.12.01 (화)`로 보인다.
String _dateLabel(DateTime date) {
  String two(int value) => value.toString().padLeft(2, '0');
  return formatLocalDate(
        '${date.year.toString().padLeft(4, '0')}-${two(date.month)}-${two(date.day)}',
      ) ??
      '';
}

String _issueText(RecruitPostField field, RecruitPostIssue issue) =>
    switch ((field, issue)) {
      (RecruitPostField.careerLevel, _) => '원하는 팀의 연주 기간을 골라 주세요.',
      (RecruitPostField.teamTypes, _) => '원하는 팀 유형을 하나 이상 골라 주세요.',
      (RecruitPostField.deadline, RecruitPostIssue.pastDate) =>
        '공고 마감일은 오늘 이후여야 해요.',
      (RecruitPostField.deadline, RecruitPostIssue.afterPerformDate) =>
        '공고 마감일은 공연 날짜보다 늦을 수 없어요.',
      (RecruitPostField.deadline, _) => '공고 마감일을 골라 주세요.',
      (RecruitPostField.description, RecruitPostIssue.tooLong) =>
        '공고 소개는 ${RecruitPostDraft.descriptionMaxLength}자까지 쓸 수 있어요.',
      (RecruitPostField.description, _) => '공고 소개를 적어 주세요.',
    };

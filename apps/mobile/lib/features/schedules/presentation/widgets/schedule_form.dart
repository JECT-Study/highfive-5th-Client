import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../models/concert_schedule.dart';
import '../../models/schedule_draft.dart';
import '../../models/schedule_failure.dart';
import '../../models/schedule_place.dart';
import '../providers/schedule_providers.dart';
import '../view_models/schedule_form_view_model.dart';
import 'schedule_date_sheet.dart';
import 'schedule_labels.dart';
import 'schedule_time_sheet.dart';

/// 일정 등록·수정 폼 (Figma `일정등록` 1372:5913·1959:19602·1742:17703, 수정 1959:19926).
///
/// 입력은 [provider]의 ViewModel로 보내고, 저장하면 [onSaved], 일정이 없어졌다는 등 더 진행할 수 없으면
/// 안내 뒤 [onClose]를 부른다. 필수 항목이 비면 아래 버튼이 눌리지 않는다.
class ScheduleForm extends ConsumerStatefulWidget {
  const ScheduleForm({
    super.key,
    required this.provider,
    required this.bands,
    required this.submitLabel,
    this.allowsPastDates = true,
    required this.onClose,
    required this.onSaved,
    this.onPickPlace,
  });

  final NotifierProvider<ScheduleFormViewModel, ScheduleFormState> provider;

  /// 이 공연의 내 팀. 두 팀 이상이면 우리 팀 공개에서 어느 팀 일정인지 고른다.
  final List<ScheduleBand> bands;

  /// 아래 버튼 글자 (등록하기 · 수정 완료).
  final String submitLabel;

  /// 날짜 시트에서 오늘 이전 날짜를 고를 수 있다. 등록은 false (서버가 받지 않는다).
  final bool allowsPastDates;
  final VoidCallback onClose;
  final ValueChanged<int> onSaved;
  final Future<SchedulePlace?> Function(BuildContext context)? onPickPlace;

  static const titleKey = ValueKey('scheduleForm_title');
  static const dateKey = ValueKey('scheduleForm_date');
  static const startTimeKey = ValueKey('scheduleForm_startTime');
  static const endTimeKey = ValueKey('scheduleForm_endTime');
  static const timeErrorKey = ValueKey('scheduleForm_timeError');
  static const teamPickerKey = ValueKey('scheduleForm_teamPicker');
  static const placeKey = ValueKey('scheduleForm_place');
  static const searchPlaceKey = ValueKey('scheduleForm_searchPlace');
  static const placeLengthErrorKey = ValueKey('scheduleForm_placeLengthError');
  static const memoKey = ValueKey('scheduleForm_memo');
  static const submitKey = ValueKey('scheduleForm_submit');
  static ValueKey<String> typeKey(ScheduleType type) =>
      ValueKey('scheduleForm_type_${type.code}');
  static ValueKey<String> visibilityKey(ScheduleVisibility visibility) =>
      ValueKey('scheduleForm_visibility_${visibility.code}');
  static ValueKey<String> bandKey(int bandId) =>
      ValueKey('scheduleForm_band_$bandId');

  @override
  ConsumerState<ScheduleForm> createState() => _ScheduleFormState();
}

class _ScheduleFormState extends ConsumerState<ScheduleForm> {
  final _title = TextEditingController();
  final _place = TextEditingController();
  final _memo = TextEditingController();

  /// 날짜·시각 시트를 여는 중. 연타로 시트가 두 개 뜨지 않게 한다.
  bool _picking = false;

  bool Function() _captureForm() {
    final provider = widget.provider;
    final current = ref.read(provider.notifier).captureForm();
    return () => mounted && widget.provider == provider && current();
  }

  Future<void> _pickPlace() async {
    final pick = widget.onPickPlace;
    if (_picking || pick == null || ref.read(widget.provider).locked) return;
    final model = ref.read(widget.provider.notifier);
    _picking = true;
    FocusScope.of(context).unfocus();
    try {
      await model.pickPlace(() => pick(context));
    } finally {
      _picking = false;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _place.dispose();
    _memo.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    if (_picking) return;
    final current = _captureForm();
    final model = ref.read(widget.provider.notifier);
    _picking = true;
    final picked = await showScheduleDateSheet(
      context,
      today: ref.read(scheduleClockProvider)(),
      initialDate: ref.read(widget.provider).draft.date,
      allowsPastDates: widget.allowsPastDates,
    );
    _picking = false;
    if (picked == null || !current()) return;
    model.setDate(picked);
  }

  Future<void> _pickTime({required bool start}) async {
    if (_picking) return;
    final current = _captureForm();
    final model = ref.read(widget.provider.notifier);
    _picking = true;
    final draft = ref.read(widget.provider).draft;
    final picked = await showScheduleTimeSheet(
      context,
      title: start ? '시작 시간' : '끝나는 시간',
      selected: start ? draft.startTime : draft.endTime,
    );
    _picking = false;
    if (picked == null || !current()) return;
    start ? model.setStartTime(picked.$1) : model.setEndTime(picked.$1);
  }

  Future<void> _failed(ScheduleFailureReason reason) async {
    final current = _captureForm();
    final model = ref.read(widget.provider.notifier);
    final (title, message, leave) = switch (reason) {
      ScheduleFailureReason.missing => (
        '일정을 찾을 수 없어요',
        '이미 삭제된 일정일 수 있어요.',
        true,
      ),
      ScheduleFailureReason.forbidden => (
        '일정을 고칠 수 없어요',
        '일정은 등록한 사람만 고칠 수 있어요.',
        true,
      ),
      ScheduleFailureReason.failed => (
        '일정을 저장하지 못했어요',
        '입력한 내용은 그대로 있어요. 잠시 후 다시 시도해 주세요.',
        false,
      ),
    };
    await showAppDialog(
      context,
      title: title,
      message: message,
      confirmLabel: '확인',
    );
    if (!current()) return;
    model.dismissFailure();
    if (leave) widget.onClose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = widget.provider;
    ref.listen(provider, (previous, next) {
      if (previous?.scheduleId == null && next.scheduleId != null) {
        widget.onSaved(next.scheduleId!);
      } else if (previous?.failure == null && next.failure != null) {
        _failed(next.failure!);
      }
    });
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    final current = _captureForm();
    void edit(VoidCallback action) {
      if (current()) action();
    }

    final colors = context.colors;
    final textStyles = context.textStyles;
    final draft = state.draft;
    // 같은 값은 건드리지 않아 진행 중인 조합 영역과 커서를 보존한다.
    for (final (controller, text) in [
      (_title, draft.title),
      (_place, draft.place),
      (_memo, draft.memo),
    ]) {
      if (controller.text != text) {
        controller.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
    final locked = state.locked;
    final hint = textStyles.caption1Regular.copyWith(
      color: colors.labelAlternative,
    );

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x3,
              AppSpacing.x5,
              AppSpacing.x5,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: AppSpacing.x6,
              children: [
                AppFormSection(
                  title: '일정 이름',
                  required: true,
                  children: [
                    AppTextField(
                      key: ScheduleForm.titleKey,
                      controller: _title,
                      enabled: !locked,
                      hintText: '일정 이름 (ex. 합동 리허설)',
                      textInputAction: TextInputAction.next,
                      onChanged: (value) =>
                          edit(() => viewModel.setTitle(value)),
                    ),
                  ],
                ),
                AppFormSection(
                  title: '유형',
                  required: true,
                  children: [
                    Wrap(
                      spacing: AppSpacing.x2,
                      runSpacing: AppSpacing.x2,
                      children: [
                        for (final type in ScheduleType.values)
                          AppChip(
                            key: ScheduleForm.typeKey(type),
                            label: type.label,
                            selected: draft.type == type,
                            onTap: locked
                                ? null
                                : () => edit(() => viewModel.selectType(type)),
                          ),
                      ],
                    ),
                  ],
                ),
                // 명세상 시간은 선택이라 Figma `날짜 / 시간*`을 날짜(필수)와 시간(선택)으로 나눴다.
                AppFormSection(
                  title: '날짜',
                  required: true,
                  children: [
                    AppDropdown(
                      key: ScheduleForm.dateKey,
                      value: switch (draft.date) {
                        final date? => dateLabel(date),
                        null => null,
                      },
                      hintText: '날짜를 골라 주세요',
                      onTap: locked ? null : () => edit(_pickDate),
                    ),
                  ],
                ),
                AppFormSection(
                  title: '시간',
                  hint: '선택',
                  children: [
                    Row(
                      spacing: AppSpacing.x2,
                      children: [
                        Expanded(
                          child: AppDropdown(
                            key: ScheduleForm.startTimeKey,
                            value: draft.startTime?.label,
                            hintText: '시작',
                            onTap: locked
                                ? null
                                : () => edit(() => _pickTime(start: true)),
                          ),
                        ),
                        Text('-', style: hint),
                        Expanded(
                          child: AppDropdown(
                            key: ScheduleForm.endTimeKey,
                            value: draft.endTime?.label,
                            hintText: '끝',
                            // 시작을 먼저 고른다.
                            onTap: locked || draft.startTime == null
                                ? null
                                : () => edit(() => _pickTime(start: false)),
                          ),
                        ),
                      ],
                    ),
                    if (draft.hasTimeOrderIssue)
                      Text(
                        '끝나는 시간은 시작 시간보다 늦어야 해요.',
                        key: ScheduleForm.timeErrorKey,
                        style: textStyles.caption1Regular.copyWith(
                          color: colors.statusDestructive,
                        ),
                      ),
                  ],
                ),
                AppFormSection(
                  title: '공개 범위',
                  required: true,
                  children: [
                    Row(
                      spacing: AppSpacing.x2,
                      children: [
                        for (final visibility in ScheduleVisibility.values)
                          Expanded(
                            child: _SegmentButton(
                              key: ScheduleForm.visibilityKey(visibility),
                              label: visibility.label,
                              selected: draft.visibility == visibility,
                              onTap: locked
                                  ? null
                                  : () => edit(
                                      () => viewModel.selectVisibility(
                                        visibility,
                                      ),
                                    ),
                            ),
                          ),
                      ],
                    ),
                    if (draft.visibility == ScheduleVisibility.team) ...[
                      Text("'우리 팀만'은 일정 탭에서 우리 팀에게만 보여요.", style: hint),
                      if (widget.bands.length > 1)
                        _TeamPicker(
                          key: ScheduleForm.teamPickerKey,
                          bands: widget.bands,
                          selected: draft.bandIds,
                          onTap: locked
                              ? null
                              : (band) =>
                                    edit(() => viewModel.toggleBand(band)),
                        ),
                    ],
                  ],
                ),
                AppFormSection(
                  title: '장소',
                  hint: '선택',
                  children: [
                    AppTextField(
                      key: ScheduleForm.placeKey,
                      controller: _place,
                      enabled: !locked,
                      invalid:
                          draft.storedPlace.length >
                              ScheduleDraft.placeMaxLength ||
                          !(draft.selectedPlace?.canStore ?? true),
                      hintText: '장소 이름이나 주소 (ex. 홍대 합주실 A룸)',
                      textInputAction: TextInputAction.next,
                      onChanged: (value) =>
                          edit(() => viewModel.setPlace(value)),
                      suffix: widget.onPickPlace == null
                          ? null
                          : AppIconButton(
                              key: ScheduleForm.searchPlaceKey,
                              icon: const AppIcon(AppIcons.search),
                              tooltip: '장소 검색',
                              onPressed: locked ? null : () => edit(_pickPlace),
                            ),
                    ),
                    if (draft.selectedPlace case final place?
                        when place.address.trim().isNotEmpty)
                      Text(place.address, style: hint),
                    if (draft.storedPlace.length > ScheduleDraft.placeMaxLength)
                      Text(
                        key: ScheduleForm.placeLengthErrorKey,
                        draft.selectedPlace == null
                            ? '장소는 ${draft.storedPlace.length}/200자예요. 입력 내용을 줄여 주세요.'
                            : '이름·주소·좌표를 합쳐 ${draft.storedPlace.length}/200자예요. '
                                  '장소 검색에서 상세 주소를 줄여 다시 선택하거나 장소 입력을 직접 수정해 주세요. '
                                  '직접 수정하면 주소와 지도 위치가 해제돼요.',
                        style: textStyles.caption1Regular.copyWith(
                          color: colors.statusDestructive,
                        ),
                      ),
                  ],
                ),
                AppFormSection(
                  title: '메모',
                  hint: '선택',
                  children: [
                    AppTextArea(
                      key: ScheduleForm.memoKey,
                      controller: _memo,
                      enabled: !locked,
                      maxLength: ScheduleDraft.memoMaxLength,
                      hintText: '준비물이나 참고할 내용을 적어주세요.',
                      onChanged: (value) =>
                          edit(() => viewModel.setMemo(value)),
                    ),
                  ],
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
              key: ScheduleForm.submitKey,
              label: widget.submitLabel,
              loading: state.submitting,
              onPressed: state.canSubmit ? () => edit(viewModel.submit) : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// Figma 공개 범위 버튼: 둘 중 하나를 고르는 네모 버튼. 고르면 진한 바탕 + 흰 글자.
class _SegmentButton extends StatelessWidget {
  const _SegmentButton({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  static const _height = 40.0; // Figma: 공개 범위 버튼 높이

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? colors.labelNormal : colors.backgroundNormal,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          side: BorderSide(
            color: selected ? colors.labelNormal : colors.lineNormal,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: _height,
            child: Center(
              child: Text(
                label,
                style:
                    (selected
                            ? context.textStyles.body1SemiBold
                            : context.textStyles.body1Regular)
                        .copyWith(
                          color: selected
                              ? colors.staticWhite
                              : colors.labelNormal,
                        ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Figma 1742:17703 "어느팀 일정인가요?". 두 팀에 속하면 하나 또는 둘 다 고른다.
class _TeamPicker extends StatelessWidget {
  const _TeamPicker({
    super.key,
    required this.bands,
    required this.selected,
    required this.onTap,
  });

  final List<ScheduleBand> bands;
  final Set<int> selected;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final onTap = this.onTap;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.fillNormal,
        borderRadius: BorderRadius.circular(AppRadius.md),
      ),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x2_5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x2_5,
          children: [
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '어느 팀 일정인가요? ',
                    style: textStyles.body1Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  TextSpan(
                    text: '둘 다 고르면 두 팀 모두에게 보여요.',
                    style: textStyles.caption1Regular.copyWith(
                      color: colors.labelAlternative,
                    ),
                  ),
                ],
              ),
            ),
            Wrap(
              spacing: AppSpacing.x2,
              runSpacing: AppSpacing.x2,
              children: [
                for (final band in bands)
                  AppChip(
                    key: ScheduleForm.bandKey(band.bandId),
                    label: band.name,
                    selected: selected.contains(band.bandId),
                    onTap: onTap == null ? null : () => onTap(band.bandId),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

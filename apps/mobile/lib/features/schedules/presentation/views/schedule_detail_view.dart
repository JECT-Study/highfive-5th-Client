import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/show_date_card.dart';
import '../../../../shared/widgets/show/show_header.dart';
import '../../models/concert_schedule.dart';
import '../../models/schedule_failure.dart';
import '../providers/schedule_providers.dart';
import '../view_models/schedule_delete_view_model.dart';
import '../widgets/schedule_delete_sheet.dart';
import '../widgets/schedule_labels.dart';

/// 일정 상세 (Figma `일정` 등록한 사람 1742:17390, 다른 사람 1946:17003).
///
/// 날짜·시간·장소·메모와 등록한 사람을 보인다. 등록한 본인만 삭제하기·수정하기를 보고, 다른 사람은 닫기만 본다.
/// Figma의 지도와 "지도 앱에서 보기"는 앱에 지도 기능이 없어 공연 정보처럼 장소 이름과 주소 글자만 보인다.
class ScheduleDetailView extends ConsumerStatefulWidget {
  const ScheduleDetailView({
    super.key,
    required this.concertId,
    required this.scheduleId,
    required this.onBack,
    this.onEdit,
  });

  /// 주소의 공연·일정 ID. 하나라도 null이면 주소가 잘못된 것으로 보고 없는 일정 안내를 보인다.
  final int? concertId;
  final int? scheduleId;
  final VoidCallback onBack;

  /// 수정 화면을 열고, 닫힐 때 끝나는 Future를 돌려준다. null이면 수정하기를 누를 수 없다.
  final Future<void> Function(int scheduleId)? onEdit;

  static const unavailableKey = ValueKey('scheduleDetail_unavailable');
  static const editKey = ValueKey('scheduleDetail_edit');
  static const deleteKey = ValueKey('scheduleDetail_delete');
  static const closeKey = ValueKey('scheduleDetail_close');
  static const memoKey = ValueKey('scheduleDetail_memo');
  static const addressKey = ValueKey('scheduleDetail_address');

  /// Figma: 주소는 장소 값과 같은 줄에서 시작한다 (이름 칸 40 + 간격 12).
  static const _valueInset = 40.0 + AppSpacing.x3;

  @override
  ConsumerState<ScheduleDetailView> createState() => _ScheduleDetailViewState();
}

class _ScheduleDetailViewState extends ConsumerState<ScheduleDetailView> {
  /// 삭제 확인 시트나 수정 화면이 열려 있다. 연타로 두 번 열지 않는다.
  var _busy = false;

  ScheduleKey? get _key => switch ((widget.concertId, widget.scheduleId)) {
    (final concertId?, final scheduleId?) => (
      concertId: concertId,
      scheduleId: scheduleId,
    ),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final key = _key;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: '일정',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: widget.onBack,
        ),
      ),
      body: key == null ? _missing() : _body(key),
    );
  }

  Widget _body(ScheduleKey key) {
    ref.listen(scheduleDeleteProvider(key), (previous, next) {
      if (!(previous?.deleted ?? false) && next.deleted) {
        widget.onBack();
      } else if (previous?.failure == null && next.failure != null) {
        _deleteFailed(key, next.failure!);
      }
    });
    final detail = ref.watch(scheduleDetailProvider(key));
    final deletion = ref.watch(scheduleDeleteProvider(key));
    final deleting = deletion.deleting;
    // 지운 뒤 다시 읽어 없어진 일정은 닫히는 동안에도 이전 내용을 둔다.
    if (detail.value case final schedule?
        when !detail.hasError || deleting || deletion.deleted) {
      return _content(key, schedule, deleting: deleting);
    }
    return switch (detail) {
      AsyncValue(
        error: ScheduleFailure(reason: ScheduleFailureReason.missing),
      ) =>
        _missing(),
      AsyncValue(hasError: true, isLoading: false) => ErrorView(
        message: '일정을 불러오지 못했어요. 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(scheduleDetailProvider(key)),
      ),
      _ => const LoadingView(),
    };
  }

  Widget _missing() => ErrorView(
    key: ScheduleDetailView.unavailableKey,
    message: '일정을 찾을 수 없어요. 이미 삭제됐을 수 있어요.',
    actionLabel: '이전 화면으로',
    onAction: widget.onBack,
  );

  Future<void> _delete(ScheduleKey key, ConcertSchedule schedule) async {
    if (_busy) return;
    _busy = true;
    try {
      if (await showScheduleDeleteSheet(context, schedule: schedule) &&
          mounted) {
        await ref.read(scheduleDeleteProvider(key).notifier).delete(schedule);
      }
    } finally {
      _busy = false;
    }
  }

  Future<void> _edit(int scheduleId) async {
    final edit = widget.onEdit;
    if (_busy || edit == null) return;
    _busy = true;
    try {
      // 수정 결과는 저장소 알림으로 상세가 다시 읽는다.
      await edit(scheduleId);
    } finally {
      _busy = false;
    }
  }

  Future<void> _deleteFailed(
    ScheduleKey key,
    ScheduleFailureReason reason,
  ) async {
    final message = switch (reason) {
      ScheduleFailureReason.missing => '이미 삭제된 일정이에요.',
      ScheduleFailureReason.forbidden => '일정은 등록한 사람만 지울 수 있어요.',
      ScheduleFailureReason.failed => '잠시 후 다시 시도해 주세요.',
    };
    await showAppDialog(
      context,
      title: '일정을 삭제하지 못했어요',
      message: message,
      confirmLabel: '확인',
    );
    if (!mounted) return;
    ref.read(scheduleDeleteProvider(key).notifier).dismissFailure();
    if (reason == ScheduleFailureReason.missing) widget.onBack();
  }

  Widget _content(
    ScheduleKey key,
    ConcertSchedule schedule, {
    required bool deleting,
  }) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    final time = timeRangeLabel(schedule.startTime, schedule.endTime);
    final memo = schedule.memo;
    final address = schedule.address;
    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x2_5,
                    AppSpacing.x5,
                    AppSpacing.x6,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.x3,
                    children: [
                      ShowDateCard(
                        day: '${schedule.date.day}',
                        weekday: weekdayLabel(schedule.date),
                        title: schedule.title,
                        type: ShowDateCardType.detail,
                        tags: [schedule.type.label, schedule.visibility.tag],
                      ),
                      const SizedBox(height: AppSpacing.x1),
                      ShowHeaderInfoRow(
                        label: '날짜',
                        value: dateLabel(schedule.date),
                      ),
                      if (time != null)
                        ShowHeaderInfoRow(label: '시간', value: time),
                      if (schedule.place != null || address != null)
                        ShowHeaderInfoRow(
                          label: '장소',
                          value: schedule.place ?? address!,
                        ),
                      if (schedule.place != null && address != null)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: ScheduleDetailView._valueInset,
                          ),
                          child: Text(
                            address,
                            key: ScheduleDetailView.addressKey,
                            style: textStyles.body1Regular.copyWith(
                              color: colors.labelNeutral,
                            ),
                          ),
                        ),
                      if (memo != null) ...[
                        const SizedBox(height: AppSpacing.x3),
                        Text(
                          '메모',
                          style: textStyles.body1Bold.copyWith(
                            color: colors.labelNormal,
                          ),
                        ),
                        DecoratedBox(
                          key: ScheduleDetailView.memoKey,
                          decoration: BoxDecoration(
                            color: colors.fillNormal,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(AppSpacing.x3_5),
                            child: Text(
                              memo,
                              style: textStyles.body1Regular.copyWith(
                                color: colors.labelNormal,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                ColoredBox(
                  color: colors.lineAlternative,
                  child: const SizedBox(height: AppSpacing.x2),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.x5),
                  child: _Author(schedule: schedule),
                ),
              ],
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x2_5,
              AppSpacing.x5,
              AppSpacing.x5,
            ),
            child: schedule.isMine
                ? Row(
                    spacing: AppSpacing.x2,
                    children: [
                      Expanded(
                        child: AppButton(
                          key: ScheduleDetailView.deleteKey,
                          label: '삭제하기',
                          variant: AppButtonVariant.weak,
                          loading: deleting,
                          onPressed: deleting
                              ? null
                              : () => _delete(key, schedule),
                        ),
                      ),
                      Expanded(
                        child: AppButton(
                          key: ScheduleDetailView.editKey,
                          label: '수정하기',
                          onPressed: deleting || widget.onEdit == null
                              ? null
                              : () => _edit(schedule.scheduleId),
                        ),
                      ),
                    ],
                  )
                : SizedBox(
                    width: double.infinity,
                    child: AppButton(
                      key: ScheduleDetailView.closeKey,
                      label: '닫기',
                      onPressed: widget.onBack,
                    ),
                  ),
          ),
        ),
      ],
    );
  }
}

/// Figma 상세 아래 "등록": 프로필 자리, 닉네임과 팀 태그, 등록 날짜.
/// 프로필 사진은 일정 API가 없어 아직 읽지 않고 회색 원만 둔다.
class _Author extends StatelessWidget {
  const _Author({required this.schedule});

  final ConcertSchedule schedule;

  static const _avatarSize = 40.0; // Figma: 등록한 사람 사진

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x3,
      children: [
        Text(
          '등록',
          style: textStyles.body1Regular.copyWith(
            color: colors.labelAlternative,
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: AppSpacing.x3,
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.fillStrong,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: _avatarSize),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.x1_5,
                children: [
                  Text(
                    schedule.authorName,
                    style: textStyles.body1Bold.copyWith(
                      color: colors.labelNormal,
                    ),
                  ),
                  if (schedule.authorBands.isNotEmpty)
                    Wrap(
                      spacing: AppSpacing.x1,
                      runSpacing: AppSpacing.x1,
                      children: [
                        for (final band in schedule.authorBands)
                          AppTag(label: band.name, size: AppTagSize.medium),
                      ],
                    ),
                ],
              ),
            ),
            Text(
              '${longDateLabel(schedule.createdAt)} 등록',
              style: textStyles.caption1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

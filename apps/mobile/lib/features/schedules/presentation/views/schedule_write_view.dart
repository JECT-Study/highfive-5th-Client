import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/schedule_failure.dart';
import '../../models/schedule_place.dart';
import '../providers/schedule_providers.dart';
import '../view_models/schedule_form_view_model.dart';
import '../widgets/schedule_form.dart';

/// 일정 등록(`scheduleId` 없음)·수정 (Figma `일정등록` 1372:5913, 수정 1959:19926).
///
/// 공연 페이지 일정 탭의 "일정 등록" 또는 일정 상세의 "수정하기"로 들어온다. 참여 팀 멤버 누구나 등록하고,
/// 수정은 등록한 본인만 한다. 저장하면 [onClose]로 돌아가고, 목록·상세는 저장소 알림으로 다시 읽는다.
class ScheduleWriteView extends ConsumerWidget {
  const ScheduleWriteView({
    super.key,
    required this.concertId,
    this.scheduleId,
    required this.onClose,
    this.onPickPlace,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 없는 공연 안내를 보인다.
  final int? concertId;

  /// 고칠 일정. null이면 새로 등록한다.
  final int? scheduleId;
  final VoidCallback onClose;
  final Future<SchedulePlace?> Function(BuildContext context)? onPickPlace;

  static const formKey = ValueKey('scheduleWrite_form');
  static const unavailableKey = ValueKey('scheduleWrite_unavailable');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concertId = this.concertId;
    final editing = scheduleId != null;
    return Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: editing ? '일정 수정' : '일정 등록',
        leading: AppIconButton(
          key: const ValueKey('scheduleWrite_close'),
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        child: concertId == null
            ? _unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.')
            : switch (ref.watch(scheduleMemberProvider(concertId))) {
                AsyncValue(error: ApiException(code: 'CONCERT_001')) =>
                  _unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'),
                AsyncValue(error: ApiException(code: 'AUTH_005')) =>
                  _unavailable('이 공연에 참여한 팀만 볼 수 있어요.'),
                AsyncValue(hasError: true, isLoading: false) => ErrorView(
                  message: '공연 정보를 불러오지 못했어요. 다시 시도해 주세요.',
                  actionLabel: '다시 시도',
                  onAction: () =>
                      ref.invalidate(scheduleMemberProvider(concertId)),
                ),
                AsyncValue(value: final member?, isLoading: false) =>
                  member.bands.isEmpty
                      ? _unavailable('이 공연에 참여한 팀만 일정을 등록할 수 있어요.')
                      : switch (scheduleId) {
                          null => ScheduleForm(
                            key: formKey,
                            provider: scheduleCreateProvider(concertId),
                            bands: member.bands,
                            submitLabel: '등록하기',
                            // 서버가 오늘 이전 날짜의 등록을 받지 않는다 (CONCERT_015). 수정은 받는다.
                            allowsPastDates: false,
                            onClose: onClose,
                            onPickPlace: onPickPlace,
                            onSaved: (_) => onClose(),
                          ),
                          final scheduleId => _edit(ref, (
                            concertId: concertId,
                            scheduleId: scheduleId,
                          ), member),
                        },
                _ => const LoadingView(),
              },
      ),
    );
  }

  /// 일정을 읽은 뒤에만 수정 폼을 보인다. 저장 뒤 다시 읽는 동안에도 폼을 그대로 둔다.
  Widget _edit(WidgetRef ref, ScheduleKey key, ScheduleMember member) {
    final detail = ref.watch(scheduleDetailProvider(key));
    if (detail.value case final schedule?) {
      if (!schedule.isMine) {
        return _unavailable('일정은 등록한 사람만 고칠 수 있어요.');
      }
      return ScheduleForm(
        key: formKey,
        provider: scheduleEditProvider(key),
        bands: member.bands,
        submitLabel: '수정 완료',
        onClose: onClose,
        onPickPlace: onPickPlace,
        onSaved: (_) => onClose(),
      );
    }
    return switch (detail) {
      AsyncValue(
        error: ScheduleFailure(reason: ScheduleFailureReason.missing),
      ) =>
        _unavailable('일정을 찾을 수 없어요. 이미 삭제됐을 수 있어요.'),
      AsyncValue(hasError: true, isLoading: false) => ErrorView(
        message: '일정을 불러오지 못했어요. 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(scheduleDetailProvider(key)),
      ),
      _ => const LoadingView(),
    };
  }

  Widget _unavailable(String message) => ErrorView(
    key: unavailableKey,
    message: message,
    actionLabel: '돌아가기',
    onAction: onClose,
  );
}

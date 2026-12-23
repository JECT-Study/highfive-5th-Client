import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/app_notification.dart';
import '../view_models/notification_list_view_model.dart';

/// 알림 화면 (Figma 알림-목록 1698:8123, 알림-비어있음 1698:8023).
///
/// 홈 상단 종과 푸시 알림을 누르면 열린다. 서버 알림을 최신순으로 칩·날짜별로 보인다.
/// 한 줄을 누르면 읽음으로 바꾸고, 대상이 있으면 [onOpenTarget]으로 연다.
class NotificationListView extends ConsumerWidget {
  const NotificationListView({
    super.key,
    required this.onBack,
    this.onOpenTarget,
  });

  final VoidCallback onBack;

  /// 알림 대상(밴드·채팅방·공연의 탭·티켓 신청)을 연다.
  final ValueChanged<NotificationTarget>? onOpenTarget;

  static const markAllReadKey = ValueKey('notifications_markAllRead');
  static const emptyKey = ValueKey('notifications_empty');
  static const failureKey = ValueKey('notifications_failure');
  static const loadMoreRetryKey = ValueKey('notifications_loadMoreRetry');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationListViewModelProvider);
    final viewModel = ref.read(notificationListViewModelProvider.notifier);
    ref.listen(
      notificationListViewModelProvider.select((value) => value.value?.notice),
      (_, notice) {
        if (notice == null) return;
        viewModel.noticeShown();
        showAppToast(context, switch (notice) {
          NotificationListNotice.markAllFailed =>
            '모두 읽음으로 바꾸지 못했어요. 다시 시도해 주세요.',
        });
      },
    );
    final state = notifications.value;
    final colors = context.colors;
    return Scaffold(
      appBar: AppTopBar(
        title: '알림',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로',
          onPressed: onBack,
        ),
        trailing: state == null || state.isEmpty
            ? null
            : TextButton(
                key: markAllReadKey,
                onPressed: state.hasUnread ? viewModel.markAllRead : null,
                style: TextButton.styleFrom(
                  foregroundColor: colors.labelNeutral,
                  disabledForegroundColor: colors.labelAssistive,
                  textStyle: context.textStyles.body1Regular,
                  padding: EdgeInsets.zero,
                ).copyWith(overlayColor: noPressOverlay),
                child: const Text('모두 읽음'),
              ),
      ),
      body: SafeArea(
        top: false,
        child: notifications.when(
          skipLoadingOnRefresh: false,
          loading: () => const LoadingView.avatarList(),
          error: (_, _) => ErrorView(
            key: failureKey,
            message: '알림을 불러오지 못했어요. 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            onAction: viewModel.refresh,
          ),
          data: (state) => state.isEmpty
              ? const _EmptyNotifications(key: emptyKey)
              : _NotificationList(
                  state: state,
                  viewModel: viewModel,
                  onOpenTarget: onOpenTarget,
                ),
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({
    required this.state,
    required this.viewModel,
    required this.onOpenTarget,
  });

  final NotificationListState state;
  final NotificationListViewModel viewModel;
  final ValueChanged<NotificationTarget>? onOpenTarget;

  /// 칩 순서 (Figma: 전체 · 문의 · 공연 소식 · 티켓). 역할 알림은 칩 없이 전체에만 보인다.
  static const _chips = <NotificationCategory?>[
    null,
    NotificationCategory.inquiry,
    NotificationCategory.concert,
    NotificationCategory.ticket,
  ];

  @override
  Widget build(BuildContext context) {
    final groups = state.groups;
    return RefreshIndicator(
      onRefresh: viewModel.reload,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.x5,
                vertical: AppSpacing.x2_5,
              ),
              child: Wrap(
                spacing: AppSpacing.x2,
                runSpacing: AppSpacing.x2,
                children: [
                  for (final category in _chips)
                    AppChip(
                      key: ValueKey(
                        'notifications_chip_${category?.name ?? 'all'}',
                      ),
                      label: category?.label ?? '전체',
                      selected: state.filter == category,
                      onTap: () => viewModel.selectFilter(category),
                    ),
                ],
              ),
            ),
          ),
          if (groups.isEmpty && !state.hasNext)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyView(message: '이 종류의 알림은 아직 없어요.'),
            ),
          // 머리글·줄·끝 표시를 한 목록에 둔다. 목록은 화면 가까이 온 칸만 만들어,
          // 끝 표시가 보일 때만 다음 페이지를 읽는다.
          SliverList.list(
            children: [
              for (final group in groups) ...[
                _PeriodHeader(group.period.label),
                for (final item in group.items)
                  NotificationRow(
                    key: ValueKey('notifications_row_${item.id}'),
                    icon: _iconOf(item.category),
                    title: item.title,
                    message: item.message,
                    time: state.timeLabel(item),
                    unread: !item.read,
                    onTap: () {
                      viewModel.markRead(item.id);
                      if ((item.target, onOpenTarget) case (
                        final target?,
                        final open?,
                      )) {
                        open(target);
                      }
                    },
                  ),
              ],
              _footer(),
            ],
          ),
        ],
      ),
    );
  }

  /// 목록 끝. 보이면 다음 페이지를 읽는다 (칩으로 걸러 짧은 목록도 끝까지 읽는다).
  Widget _footer() {
    if (state.loadingMore) {
      return const Padding(
        padding: EdgeInsets.all(AppSpacing.x4),
        child: LoadingView(),
      );
    }
    if (state.loadMoreFailed) {
      return Padding(
        padding: const EdgeInsets.all(AppSpacing.x4),
        child: Center(
          child: AppButton(
            key: NotificationListView.loadMoreRetryKey,
            label: '더 불러오기',
            onPressed: viewModel.retryLoadMore,
            variant: AppButtonVariant.weak,
            size: AppButtonSize.medium,
          ),
        ),
      );
    }
    if (!state.hasNext) return const SizedBox(height: AppSpacing.x5);
    // 읽은 개수가 바뀌면 새로 만들어 다시 부른다.
    return _LoadMoreTrigger(
      key: ValueKey(state.notifications.length),
      onVisible: viewModel.loadMore,
    );
  }

  static AppIcons _iconOf(NotificationCategory category) => switch (category) {
    NotificationCategory.inquiry => AppIcons.message,
    NotificationCategory.concert => AppIcons.megaphone,
    NotificationCategory.ticket => AppIcons.ticket,
    NotificationCategory.role => AppIcons.personSetting,
    NotificationCategory.other => AppIcons.bell,
  };
}

/// 목록 끝에 그려지면 한 번 [onVisible]을 부른다. 목록은 화면 가까이 온 것만 그린다.
class _LoadMoreTrigger extends StatefulWidget {
  const _LoadMoreTrigger({super.key, required this.onVisible});

  final VoidCallback onVisible;

  @override
  State<_LoadMoreTrigger> createState() => _LoadMoreTriggerState();
}

class _LoadMoreTriggerState extends State<_LoadMoreTrigger> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onVisible();
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox(height: AppSpacing.x8);
}

/// Figma `date` 줄 (오늘 · 이번 주).
class _PeriodHeader extends StatelessWidget {
  const _PeriodHeader(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.x5,
        vertical: AppSpacing.x1_5,
      ),
      child: Text(
        label,
        style: context.textStyles.caption1Medium.copyWith(
          color: context.colors.labelNeutral,
        ),
      ),
    );
  }
}

/// Figma 알림-비어있음 가운데 안내.
class _EmptyNotifications extends StatelessWidget {
  const _EmptyNotifications({super.key});

  static const _circleSize = 72.0; // Figma: 종 43.2 + 안쪽 여백 14.4 × 2
  static const _bellSize = 43.2; // Figma: Icon:bell

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final textStyles = context.textStyles;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: AppSpacing.x3,
          children: [
            Container(
              width: _circleSize,
              height: _circleSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.fillNormal,
                shape: BoxShape.circle,
              ),
              child: AppIcon(
                AppIcons.bell,
                size: _bellSize,
                color: colors.labelAssistive,
              ),
            ),
            Text(
              '아직 받은 알림이 없어요',
              textAlign: TextAlign.center,
              style: textStyles.title2SemiBold.copyWith(
                color: colors.labelNormal,
              ),
            ),
            Text(
              '문의, 공연, 소식, 티켓 소식이 생기면\n여기에서 알려드려요.',
              textAlign: TextAlign.center,
              style: textStyles.body1Regular.copyWith(
                color: colors.labelAlternative,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/empty_view.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/app_notification.dart';
import '../view_models/notification_list_view_model.dart';

/// 알림 화면 (Figma 알림-목록 1698:8123, 알림-비어있음 1698:8023).
///
/// 홈 상단 종과 푸시 알림을 누르면 열린다. 받은 알림을 최신순으로 칩·날짜별로 보인다.
class NotificationListView extends ConsumerWidget {
  const NotificationListView({super.key, required this.onBack});

  final VoidCallback onBack;

  static const markAllReadKey = ValueKey('notifications_markAllRead');
  static const emptyKey = ValueKey('notifications_empty');
  static const failureKey = ValueKey('notifications_failure');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notifications = ref.watch(notificationListViewModelProvider);
    final viewModel = ref.read(notificationListViewModelProvider.notifier);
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
                ),
                child: const Text('모두 읽음'),
              ),
      ),
      body: SafeArea(
        top: false,
        child: notifications.when(
          skipLoadingOnRefresh: false,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            key: failureKey,
            message: '알림을 불러오지 못했어요. 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            onAction: viewModel.refresh,
          ),
          data: (state) => state.isEmpty
              ? const _EmptyNotifications(key: emptyKey)
              : _NotificationList(state: state, viewModel: viewModel),
        ),
      ),
    );
  }
}

class _NotificationList extends StatelessWidget {
  const _NotificationList({required this.state, required this.viewModel});

  final NotificationListState state;
  final NotificationListViewModel viewModel;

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
    return CustomScrollView(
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
        if (groups.isEmpty)
          const SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyView(message: '이 종류의 알림은 아직 없어요.'),
          ),
        for (final group in groups) ...[
          SliverToBoxAdapter(child: _PeriodHeader(group.period.label)),
          SliverList.list(
            children: [
              for (final item in group.items)
                NotificationRow(
                  key: ValueKey('notifications_row_${item.id}'),
                  icon: _iconOf(item.kind.category),
                  title: item.kind.title,
                  message: item.message,
                  time: state.timeLabel(item),
                  unread: !item.read,
                  onTap: () => viewModel.markRead(item.id),
                ),
            ],
          ),
        ],
      ],
    );
  }

  static AppIcons _iconOf(NotificationCategory category) => switch (category) {
    NotificationCategory.inquiry ||
    NotificationCategory.chat => AppIcons.message,
    NotificationCategory.concert => AppIcons.megaphone,
    NotificationCategory.ticket => AppIcons.ticket,
    NotificationCategory.role => AppIcons.personSetting,
  };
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

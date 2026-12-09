import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_toast.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../models/notification_preferences.dart';
import '../view_models/notification_settings_view_model.dart';

/// 설정 화면의 "알림" 묶음 줄들. 머리글은 설정 화면이 그린다.
///
/// 값은 서버에 저장한다. 푸시를 끄면 종류별 토글은 비활성이다. 알림은 알림 화면에는 그대로 쌓인다.
class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  static const pushKey = ValueKey('notificationSettings_push');
  static const retryKey = ValueKey('notificationSettings_retry');
  static ValueKey<String> topicKey(NotificationTopic topic) =>
      ValueKey('notificationSettings_${topic.name}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(notificationSettingsViewModelProvider);
    final viewModel = ref.read(notificationSettingsViewModelProvider.notifier);
    ref.listen(
      notificationSettingsViewModelProvider.select(
        (value) => value.value?.saveFailed ?? false,
      ),
      (_, failed) {
        if (!failed) return;
        viewModel.saveFailureShown();
        showAppToast(context, '알림 설정을 저장하지 못했어요. 다시 시도해 주세요.');
      },
    );
    if (settings.hasError && !settings.isLoading) {
      return NotificationSettingRow.text(
        key: retryKey,
        title: '알림 설정을 불러오지 못했어요.',
        value: '다시 시도',
        onTap: viewModel.refresh,
      );
    }
    final state = settings.value;
    final pushEnabled = state?.pushEnabled ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotificationSettingRow.toggle(
          key: pushKey,
          title: '푸시 알림 받기',
          checked: pushEnabled,
          onChanged: state == null
              ? null
              : (enabled) async {
                  final changed = await viewModel.setPushEnabled(enabled);
                  if (changed || !context.mounted) return;
                  showAppToast(context, '휴대폰 설정 > 알림에서 이 앱을 허용해 주세요.');
                },
        ),
        for (final topic in NotificationTopic.values)
          NotificationSettingRow.toggle(
            key: topicKey(topic),
            title: topic.label,
            checked: state?.isOn(topic) ?? false,
            onChanged: pushEnabled
                ? (enabled) => viewModel.setTopic(topic, enabled)
                : null,
          ),
      ],
    );
  }
}

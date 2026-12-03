import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/sdk/app_settings.dart';
import '../../../../shared/widgets/list/notification_row.dart';
import '../../models/notification_preferences.dart';
import '../view_models/notification_settings_view_model.dart';

/// 설정 화면의 "알림" 묶음 줄들. 머리글은 설정 화면이 그린다.
///
/// 푸시를 끄면 종류별 토글은 비활성이다. 알림은 앱 안 알림 화면에만 쌓인다.
class NotificationSettingsSection extends ConsumerWidget {
  const NotificationSettingsSection({super.key});

  static const pushKey = ValueKey('notificationSettings_push');
  static ValueKey<String> topicKey(NotificationTopic topic) =>
      ValueKey('notificationSettings_${topic.name}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(notificationSettingsViewModelProvider).value;
    final viewModel = ref.read(notificationSettingsViewModelProvider.notifier);
    final pushEnabled = preferences?.pushEnabled ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        NotificationSettingRow.toggle(
          key: pushKey,
          title: '푸시 알림 받기',
          checked: pushEnabled,
          onChanged: preferences == null
              ? null
              : (enabled) async {
                  final changed = await viewModel.setPushEnabled(enabled);
                  if (changed || !context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: const Text('휴대폰 설정에서 이 앱의 알림을 허용해 주세요.'),
                        // 거부한 권한은 iOS 설정에서만 다시 켤 수 있다.
                        action: defaultTargetPlatform == TargetPlatform.iOS
                            ? SnackBarAction(
                                label: '설정 열기',
                                onPressed: openAppSettings,
                              )
                            : null,
                      ),
                    );
                },
        ),
        for (final topic in NotificationTopic.values)
          NotificationSettingRow.toggle(
            key: topicKey(topic),
            title: topic.label,
            checked: pushEnabled && (preferences?.isOn(topic) ?? false),
            onChanged: pushEnabled
                ? (enabled) => viewModel.setTopic(topic, enabled)
                : null,
          ),
      ],
    );
  }
}

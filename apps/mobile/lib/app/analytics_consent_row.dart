import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shared/widgets/list/notification_row.dart';
import 'providers.dart';

/// 사용 분석 허용 여부. 설정 화면을 열 때마다 SDK에 저장된 값을 읽는다.
final analyticsConsentProvider =
    AsyncNotifierProvider.autoDispose<AnalyticsConsent, bool>(
      AnalyticsConsent.new,
    );

class AnalyticsConsent extends AsyncNotifier<bool> {
  @override
  Future<bool> build() => ref.watch(analyticsProvider).isEnabled();

  /// 토글을 바꾼다. 바로 바꿔 보이고, 끄면 이후 이벤트·녹화를 보내지 않는다.
  Future<void> set(bool enabled) async {
    if (!state.hasValue || state.value == enabled) return;
    state = AsyncData(enabled);
    await ref.read(analyticsProvider).setEnabled(enabled);
  }
}

/// 설정 > 서비스 이용 분석 허용. 분석을 쓰지 않는 빌드(dev)에서는 숨긴다.
class AnalyticsConsentRow extends ConsumerWidget {
  const AnalyticsConsentRow({super.key});

  static const toggleKey = ValueKey('settings_analyticsConsent');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(analyticsProvider).available) return const SizedBox.shrink();
    final consent = ref.watch(analyticsConsentProvider);
    return NotificationSettingRow.toggle(
      key: toggleKey,
      title: '서비스 이용 분석 허용',
      checked: consent.value ?? false,
      onChanged: consent.hasValue
          ? ref.read(analyticsConsentProvider.notifier).set
          : null,
    );
  }
}

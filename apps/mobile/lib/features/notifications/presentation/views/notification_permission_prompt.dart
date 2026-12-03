import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../providers/notification_providers.dart';
import '../view_models/notification_permission_view_model.dart';

/// [child](로그인 화면) 위에 처음 한 번 "알림을 받아볼까요?"를 띄운다 (Figma 1965:11368).
///
/// 로그인 화면은 인증 기능이라 이 위젯을 모른다. 라우터가 감싼다.
class NotificationPermissionPrompt extends ConsumerStatefulWidget {
  const NotificationPermissionPrompt({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<NotificationPermissionPrompt> createState() =>
      _NotificationPermissionPromptState();
}

class _NotificationPermissionPromptState
    extends ConsumerState<NotificationPermissionPrompt> {
  var _asked = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (_asked || !ref.read(pushAvailableProvider)) return;
    _asked = true;
    final viewModel = ref.read(
      notificationPermissionViewModelProvider.notifier,
    );
    if (!await viewModel.shouldAsk() || !mounted) return;
    final allow = await showAppDialog(
      context,
      icon: const _BellCircle(),
      title: '알림을 받아볼까요?',
      message: '문의, 공연 소식, 티켓 소식을 바로 알려드려요.',
      cancelLabel: '나중에',
      confirmLabel: '허용',
    );
    await viewModel.answer(allow: allow);
  }

  @override
  Widget build(BuildContext context) {
    // 답을 처리하는 동안 ViewModel이 사라지지 않게 구독한다.
    if (ref.watch(pushAvailableProvider)) {
      ref.watch(notificationPermissionViewModelProvider);
    }
    return widget.child;
  }
}

/// Figma Dialog `Slot`: 회색 원 안의 종.
class _BellCircle extends StatelessWidget {
  const _BellCircle();

  static const _size = 60.0; // Figma: Slot 60

  @override
  Widget build(BuildContext context) {
    return Container(
      width: _size,
      height: _size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.colors.fillNormal,
        shape: BoxShape.circle,
      ),
      child: AppIcon(AppIcons.bell, color: context.colors.gray800),
    );
  }
}

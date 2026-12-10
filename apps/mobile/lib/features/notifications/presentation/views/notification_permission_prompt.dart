import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../view_models/notification_permission_view_model.dart';

/// 로그인을 마치면 [child](로그인 화면) 위에 "알림을 받아볼까요?"를 띄운다 (Figma 1965:11368).
///
/// 로그인 화면은 인증 기능이라 이 위젯을 모른다. 라우터가 감싸고, 로그인에 성공했는지를 [ready]로
/// 알려 준다. 답하기 전까지는 라우터가 로그인 화면에 머물게 하고, 새 사용자의 약관 동의 시트도 답한 뒤에 뜬다.
class NotificationPermissionPrompt extends ConsumerStatefulWidget {
  const NotificationPermissionPrompt({
    super.key,
    required this.ready,
    required this.child,
  });

  /// 로그인에 성공했다 (약관 동의 전이어도).
  final bool ready;
  final Widget child;

  @override
  ConsumerState<NotificationPermissionPrompt> createState() =>
      _NotificationPermissionPromptState();
}

class _NotificationPermissionPromptState
    extends ConsumerState<NotificationPermissionPrompt> {
  var _showing = false;

  void _maybeAsk() {
    if (_showing || !widget.ready) return;
    if (ref.read(notificationPermissionViewModelProvider) != true) return;
    _showing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) => _ask());
  }

  Future<void> _ask() async {
    if (!mounted) return;
    final allow = await showAppDialog(
      context,
      icon: const _BellCircle(),
      title: '알림을 받아볼까요?',
      message: '새 문의와 채팅 메시지, 공연·티켓 소식을 알려드려요.',
      cancelLabel: '나중에',
      confirmLabel: '허용',
    );
    await ref
        .read(notificationPermissionViewModelProvider.notifier)
        .answer(allow: allow);
  }

  @override
  Widget build(BuildContext context) {
    // 확인이 끝나거나(null → true) 로그인을 마치면(ready) 그때 띄운다.
    ref.watch(notificationPermissionViewModelProvider);
    _maybeAsk();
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
      child: AppIcon(AppIcons.bell, color: context.colors.iconNormal),
    );
  }
}

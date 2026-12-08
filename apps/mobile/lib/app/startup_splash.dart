import 'package:flutter/widgets.dart';

import '../features/auth/presentation/views/splash_view.dart';

/// 앱이 시작될 때 한 번만 재생한다. 그동안 세션 복원과 딥링크 처리는 계속된다.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.child});

  final Widget child;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );
  bool _finished = false;

  void _finish() {
    if (mounted && !_finished) setState(() => _finished = true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_finished) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      // 완성된 로고 한 프레임만 그린 뒤, 2초를 기다리지 않고 목적지로 간다.
      _motion.value = 1;
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else if (!_motion.isAnimating) {
      _motion.forward().then((_) => _finish());
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.topLeft,
      children: [
        ExcludeFocus(
          excluding: !_finished,
          child: Offstage(offstage: !_finished, child: widget.child),
        ),
        if (!_finished)
          AnimatedBuilder(
            animation: _motion,
            builder: (context, _) =>
                SplashView(progress: _motion.value, showAppName: true),
          ),
      ],
    );
  }
}

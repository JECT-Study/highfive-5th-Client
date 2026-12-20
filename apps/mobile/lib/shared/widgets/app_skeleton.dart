// 불러오는 동안 내용 자리를 차지하는 자리표시. 색·모션은 이 파일에서만 정한다.
// 디자이너 스켈레톤 시안이 오면 여기를 바꾼다(시안 대기 중 임시 값).
import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_radius.dart';

/// 자리표시 한 묶음. 안의 [AppSkeletonBox]·[AppSkeletonLine]은 이 묶음의 컨트롤러 하나로
/// 불러오는 동안 함께 흐려졌다 진해지기를 계속 반복한다. 기기에서 동작 줄이기를 켜면 기본 색으로 멈춘다.
/// 보조기기에는 [semanticsLabel]만 한 번 읽히고 안의 자리표시는 읽히지 않는다.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    required this.child,
    this.semanticsLabel = '불러오는 중',
  });

  final Widget child;
  final String semanticsLabel;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton>
    with SingleTickerProviderStateMixin {
  // 진함→흐림 한 방향에 걸리는 시간. 되돌아오므로 한 번 왕복은 두 배다.
  static const _fadeDuration = Duration(milliseconds: 900);

  late final _pulse = AnimationController(vsync: this, duration: _fadeDuration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse.reset();
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    // 묶음마다 자기 노드를 가져 옆 묶음이나 부모의 글과 합쳐 읽히지 않는다.
    container: true,
    label: widget.semanticsLabel,
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: _SkeletonScope(animation: _pulse, child: widget.child),
      ),
    ),
  );
}

/// 묶음의 컨트롤러를 안쪽 상자에 전달한다.
class _SkeletonScope extends InheritedWidget {
  const _SkeletonScope({required this.animation, required super.child});

  final Animation<double> animation;

  static Animation<double>? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_SkeletonScope>()?.animation;

  @override
  bool updateShouldNotify(_SkeletonScope oldWidget) =>
      animation != oldWidget.animation;
}

/// 사진·카드 같은 사각 자리. [width]가 없으면 부모 폭을 채운다.
/// [AppSkeleton] 밖에서는 움직이지 않는 기본 색으로 그린다.
class AppSkeletonBox extends StatelessWidget {
  const AppSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = AppRadius.xs,
  });

  /// 프로필 사진 같은 원형 자리.
  const AppSkeletonBox.circle({super.key, required double size})
    : width = size,
      height = size,
      radius = AppRadius.full;

  final double? width;
  final double height;
  final double radius;

  static const _maxAlpha = 1.0; // 가장 진할 때: 토큰 색 그대로
  static const _minAlpha = 0.45; // 가장 흐릴 때 토큰 색의 알파에 곱하는 비율

  @override
  Widget build(BuildContext context) {
    final color = context.colors.fillStrong;
    final borderRadius = BorderRadius.circular(radius);
    Widget paint(double alpha) => DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: color.a * alpha),
        borderRadius: borderRadius,
      ),
    );

    final pulse = _SkeletonScope.maybeOf(context);
    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: pulse == null
          ? paint(_maxAlpha)
          : AnimatedBuilder(
              animation: pulse,
              builder: (context, _) =>
                  paint(_maxAlpha + (_minAlpha - _maxAlpha) * pulse.value),
            ),
    );
  }
}

/// 글 한 줄 자리. [style]의 글자 크기를 기기 글자 배율에 맞춘 높이의 막대를,
/// 행간까지 포함한 줄 높이의 가운데에 그린다. 막대 폭은 부모 폭의 [widthFactor]이고 시작 쪽에 붙는다.
class AppSkeletonLine extends StatelessWidget {
  const AppSkeletonLine({super.key, required this.style, this.widthFactor = 1});

  final TextStyle style;
  final double widthFactor;

  static const _autoLineHeight = 1.2; // 행간이 auto인 스타일의 근사

  @override
  Widget build(BuildContext context) {
    final fontSize = MediaQuery.textScalerOf(context).scale(style.fontSize!);
    return SizedBox(
      width: double.infinity,
      height: fontSize * (style.height ?? _autoLineHeight),
      child: FractionallySizedBox(
        widthFactor: widthFactor,
        alignment: AlignmentDirectional.centerStart,
        child: Center(child: AppSkeletonBox(height: fontSize)),
      ),
    );
  }
}

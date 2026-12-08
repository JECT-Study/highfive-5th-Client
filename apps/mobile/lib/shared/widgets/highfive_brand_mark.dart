import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

/// Figma ‘스플래시 (Dark)’의 브랜드 마크. progress가 1이면 정적 로고다.
class HighfiveBrandMark extends StatelessWidget {
  const HighfiveBrandMark({super.key, this.progress = 1});

  final double progress;

  @override
  Widget build(BuildContext context) {
    final hOpacity = const Interval(
      .05,
      .20,
      curve: Curves.easeOut,
    ).transform(progress);
    final spring = const Interval(
      .05,
      .375,
      curve: _LogoSpring(),
    ).transform(progress);
    final barOpacity = const Interval(
      .225,
      .35,
      curve: Curves.easeOut,
    ).transform(progress);
    final distance =
        28 *
        (1 -
            const Interval(
              .225,
              .4,
              curve: Curves.easeOut,
            ).transform(progress));
    final grow = const Interval(
      .225,
      .4,
      curve: Cubic(.45, 1.45, .8, 1),
    ).transform(progress);
    final pulse =
        const Interval(.475, .55, curve: Curves.easeOut).transform(progress) -
        const Interval(.55, .65, curve: Curves.easeInOut).transform(progress);

    Widget bar({required bool left}) => Positioned(
      left: left ? 0 : 116.4231,
      top: 35.1407,
      child: Opacity(
        opacity: barOpacity,
        child: Transform.translate(
          offset: Offset(left ? distance : -distance, 0),
          child: Transform.scale(
            scaleY: .2 + .8 * grow + .35 * pulse,
            child: SvgPicture.asset(
              left
                  ? 'assets/brand/highfive_bar_left.svg'
                  : 'assets/brand/highfive_bar_right.svg',
              width: 15.5769,
              height: 35.8342,
            ),
          ),
        ),
      ),
    );

    return Semantics(
      image: true,
      label: '하이파이브',
      textDirection: TextDirection.ltr,
      child: SizedBox(
        width: 132,
        height: 106,
        child: ClipRect(
          child: Stack(
            alignment: Alignment.topLeft,
            children: [
              bar(left: true),
              bar(left: false),
              Positioned(
                left: 23.3077,
                top: 0,
                child: Opacity(
                  opacity: hOpacity,
                  child: Transform.scale(
                    scale: .4 + .6 * spring,
                    child: SvgPicture.asset(
                      'assets/brand/highfive_h.svg',
                      width: 85.2692,
                      height: 106,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 하이파이브 워드마크. 고정된 글리프의 Noto Sans KR Bold 서브셋을 사용한다.
class HighfiveWordmark extends StatelessWidget {
  const HighfiveWordmark({super.key, required this.color, this.fontSize = 26});

  final Color color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Text(
      '하이파이브',
      maxLines: 1,
      softWrap: false,
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        inherit: false,
        fontFamily: 'HighfiveWordmark',
        fontWeight: FontWeight.w700,
        fontSize: fontSize,
        letterSpacing: -.02 * fontSize,
        height: 38 / 26,
        color: color,
      ),
    );
  }
}

/// Figma ‘스플래시 (Dark)’에서 내보낸 H 레이어의 등간격 스프링 표본.
class _LogoSpring extends Curve {
  const _LogoSpring();

  static const _samples = [
    0.0,
    .0242,
    .0871,
    .1757,
    .2793,
    .3892,
    .4987,
    .6028,
    .6982,
    .7827,
    .8552,
    .9156,
    .9641,
    1.0017,
    1.0295,
    1.0486,
    1.0606,
    1.0666,
    1.068,
    1.0659,
    1.0613,
    1.0551,
    1.048,
    1.0405,
    1.0331,
    1.026,
    1.0197,
    1.014,
    1.0092,
    1.0052,
    1.002,
    .9996,
    .9978,
    .9965,
    .9958,
    .9954,
    .9954,
    .9955,
    .9959,
    .9963,
    .9968,
    .9973,
    .9978,
    .9983,
    .9987,
    .9991,
    .9994,
    .9997,
    .9999,
    1.0001,
    1.0002,
  ];

  @override
  double transformInternal(double t) {
    final position = t * (_samples.length - 1);
    final i = position.floor();
    return _samples[i] + (_samples[i + 1] - _samples[i]) * (position - i);
  }
}

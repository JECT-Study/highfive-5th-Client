import 'package:flutter/widgets.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';

/// 세션 녹화에서 [child]를 가린다. 화면에는 그대로 보인다.
///
/// 텍스트·이미지 자동 마스킹과 별도로 계좌번호·전화번호 영역 전체를 가린다.
class ReplayMask extends StatelessWidget {
  const ReplayMask({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MixpanelMask(child: child);
}

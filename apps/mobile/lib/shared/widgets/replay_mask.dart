import 'package:flutter/widgets.dart';
import 'package:mixpanel_flutter_session_replay/mixpanel_flutter_session_replay.dart';

/// 세션 녹화에서 [child]를 가린다. 화면에는 그대로 보인다.
///
/// 녹화는 입력칸만 자동으로 가리므로, 화면에 보이는 계좌번호·전화번호는 이것으로 감싼다.
class ReplayMask extends StatelessWidget {
  const ReplayMask({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => MixpanelMask(child: child);
}

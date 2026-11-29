import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/onboarding/onboarding_popup.dart';
import '../../models/created_band.dart';
import '../providers/band_providers.dart';

/// 밴드를 만든 뒤 방 코드를 알려 주는 팝업을 띄운다 (Figma 온보딩 `popup`, 기능명세서 4 "결과").
/// 바깥 누르기·뒤로 가기로 닫히지 않고 "다음"으로만 닫힌다 (닫히면 홈으로 간다).
Future<void> showBandCreatedDialog(
  BuildContext context, {
  required CreatedBand band,
  required int memberCount,
}) => showDialog<void>(
  context: context,
  barrierDismissible: false,
  builder: (context) => PopScope(
    canPop: false,
    child: Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
      child: BandCreatedPopup(band: band, memberCount: memberCount),
    ),
  ),
);

/// 방 코드 팝업 본문. 코드 복사·공유하기·다음.
class BandCreatedPopup extends ConsumerStatefulWidget {
  const BandCreatedPopup({
    super.key,
    required this.band,
    required this.memberCount,
  });

  final CreatedBand band;

  /// 밴드를 만들 때 입력한 팀원 수 (응답에는 없어 입력값을 보인다).
  final int memberCount;

  /// 공유 시트에 넘기는 글. 기획 문구가 없어 Figma 안내 문구에 맞췄다.
  static String shareText(CreatedBand band) =>
      "highfive에서 '${band.name}' 밴드에 합류해 주세요! 방 코드 ${band.inviteCode}";

  @override
  ConsumerState<BandCreatedPopup> createState() => _BandCreatedPopupState();
}

class _BandCreatedPopupState extends ConsumerState<BandCreatedPopup> {
  /// 코드를 복사했다. 버튼 글자로 알린다 (팝업 위라 스낵바가 가려진다).
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.band.inviteCode));
    if (mounted) setState(() => _copied = true);
  }

  Future<void> _share() async {
    final box = context.findRenderObject() as RenderBox?;
    await ref
        .read(shareSheetProvider)
        .shareText(
          BandCreatedPopup.shareText(widget.band),
          origin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        );
  }

  @override
  Widget build(BuildContext context) {
    final band = widget.band;
    return OnboardingPopup(
      title: '${band.name}이 만들어졌어요',
      message: '팀원들과 함께 첫 공연을 준비해요',
      codeLabel: '팀원 초대 방 코드',
      code: band.inviteCode,
      memberLabel: '팀원 ${widget.memberCount}명',
      copyLabel: _copied ? '복사했어요' : '코드복사',
      onCopyPressed: _copy,
      shareLabel: '공유하기',
      onSharePressed: _share,
      hint: "마이페이지의 '내 밴드'에서도 다시 코드를 볼 수 있어요.",
      confirmLabel: '다음',
      onConfirmPressed: () => Navigator.of(context).pop(),
    );
  }
}

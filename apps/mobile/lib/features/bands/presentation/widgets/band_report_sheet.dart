import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_list_row.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/message/report_item.dart';

/// 공백·제어 문자와 폭 없는 공백(U+200B)·한글 채움 문자(U+3164)처럼 보이지 않는 글자만 있으면 맞는다.
final _blank = RegExp(
  r'^[\p{White_Space}\p{Cc}\p{Default_Ignorable_Code_Point}]*$',
  unicode: true,
);

/// 밴드 신고 사유. Figma `다른밴드프로필-신고하기` 순서다.
///
/// 서버에 밴드 신고 API가 없어(신고는 채팅방 `POST /api/v1/chat-rooms/{roomId}/reports`뿐) 사유 코드도 없다.
/// 화면 안에서만 쓰고 어디에도 보내지 않는다.
enum BandReportReason {
  abuse('욕설 또는 비방'),
  sexualHarassment('성적인 발언이나 괴롭힘'),
  threat('협박 또는 위협'),
  transferOrLink('계좌이체 요구 혹은 외부 링크로 유도'),
  etc('기타');

  const BandReportReason(this.label);

  final String label;
}

/// 다른 팀 밴드 프로필 상단의 ⋮. `신고하기`·`닫기` 시트를 띄우고, 신고하기를 고르면 신고 시트를 띄운다.
///
/// 신고 대상인지(서버가 `isMyBand: false`로 준 프로필)는 부른 화면이 정하고 그때만 이 버튼을 둔다.
/// 버튼이 빠지면(다시 읽는 중·오류·내 밴드·다른 주소·화면 종료) 열린 시트도 닫고 적던 글자를 버린다.
class BandReportMenuButton extends StatefulWidget {
  const BandReportMenuButton({super.key});

  @override
  State<BandReportMenuButton> createState() => _BandReportMenuButtonState();
}

class _BandReportMenuButtonState extends State<BandReportMenuButton> {
  /// 버튼이 화면에 있는 동안 true. 버튼이 빠지면 열린 시트가 이 값을 보고 스스로 닫힌다.
  final _alive = ValueNotifier(true);

  /// 시트를 열고 있는 동안에는 ⋮가 다시 불려도 무시한다.
  var _opening = false;

  @override
  void dispose() {
    _alive.value = false;
    _alive.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    if (_opening) return;
    _opening = true;
    try {
      final page = ModalRoute.of(context);
      final report = await _show<bool>(const BandReportMenuSheet());
      if (report != true || !mounted || page?.isCurrent == false) return;
      await _show<void>(const BandReportSheet());
    } finally {
      _opening = false;
    }
  }

  Future<T?> _show<T>(Widget sheet) => showAppBottomSheet<T>(
    context,
    scrollable: true,
    backgroundColor: context.colors.fillNormal,
    builder: (_) => _ClosesWithButton(alive: _alive, child: sheet),
  );

  @override
  Widget build(BuildContext context) => AppIconButton(
    icon: const AppIcon(AppIcons.more),
    tooltip: '더보기',
    onPressed: _open,
  );
}

/// [alive]가 false가 되면(⋮가 화면에서 빠지면) 이 시트를 닫는다. 적던 글자는 시트와 함께 버린다.
class _ClosesWithButton extends StatefulWidget {
  const _ClosesWithButton({required this.alive, required this.child});

  final ValueListenable<bool> alive;
  final Widget child;

  @override
  State<_ClosesWithButton> createState() => _ClosesWithButtonState();
}

class _ClosesWithButtonState extends State<_ClosesWithButton> {
  @override
  void initState() {
    super.initState();
    // 버튼이 빠진 뒤에 시트가 처음 그려질 수도 있다 (신고하기를 누른 프레임에 프로필이 바뀐 경우).
    if (widget.alive.value) {
      widget.alive.addListener(_closeIfGone);
    } else {
      _close();
    }
  }

  @override
  void dispose() {
    widget.alive.removeListener(_closeIfGone);
    super.dispose();
  }

  void _closeIfGone() {
    if (!widget.alive.value) _close();
  }

  /// 버튼이 트리에서 빠지는 중에는 경로를 바꿀 수 없어 그 프레임이 끝난 뒤 닫는다.
  void _close() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) route.navigator?.removeRoute(route);
  });

  @override
  Widget build(BuildContext context) => widget.child;
}

/// ⋮ 시트 (Figma `다른밴드프로필-신고하기`). 신고하기를 고르면 true, 닫으면 null이다.
class BandReportMenuSheet extends StatelessWidget {
  const BandReportMenuSheet({super.key});

  static const reportKey = ValueKey('bandReport_menuReport');
  static const closeKey = ValueKey('bandReport_menuClose');

  @override
  Widget build(BuildContext context) {
    void close([bool? report]) {
      // 한 프레임에 두 번 불려도 이미 닫히는 시트 아래의 화면까지 닫지 않는다.
      if (ModalRoute.of(context)?.isCurrent != true) return;
      Navigator.of(context).pop(report);
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        AppListRow(
          key: reportKey,
          leading: const AppIcon(AppIcons.report),
          title: '신고하기',
          onTap: () => close(true),
        ),
        AppButton(
          key: closeKey,
          label: '닫기',
          variant: AppButtonVariant.weak,
          onRaisedSurface: true,
          onPressed: () => close(),
        ),
      ],
    );
  }
}

/// 밴드 신고 시트 (Figma `다른밴드프로필-신고하기`). 사유 하나를 고르고 고른 줄 아래에 자세한 사유를 적는다.
///
/// 서버가 밴드 신고를 받지 않아 아무것도 보내거나 저장하지 않는다. 제출 전부터 준비 중 안내를 보이고,
/// 제출을 눌러도 시트를 닫거나 적은 글자를 지우지 않고 그 안내를 경고로 바꿔 보내지 않았음을 알린다.
class BandReportSheet extends StatefulWidget {
  const BandReportSheet({super.key});

  /// 자세한 사유 최대 길이(문자 단위, 시안의 `/200`).
  static const detailMaxLength = 200;

  static const submitKey = ValueKey('bandReport_submit');

  static ValueKey<String> reasonKey(BandReportReason reason) =>
      ValueKey('bandReport_reason_${reason.name}');

  /// 사유를 골랐고, 내용이 [detailMaxLength]자 이하이고, 기타면 보이는 글자가 있을 때만 true.
  /// 공백·줄바꿈과 폭 없는 공백·한글 채움 문자처럼 보이지 않는 글자만 있으면 내용이 없는 것으로 본다.
  /// 글자 수는 입력칸 카운터와 같은 문자(그래핌) 단위다. 한글 조합 중에는 잠깐 한도를 넘을 수 있어 여기서도 본다.
  static bool canSubmit(BandReportReason? reason, String detail) =>
      reason != null &&
      detail.characters.length <= detailMaxLength &&
      (reason != BandReportReason.etc || !_blank.hasMatch(detail));

  @override
  State<BandReportSheet> createState() => _BandReportSheetState();
}

class _BandReportSheetState extends State<BandReportSheet> {
  BandReportReason? _reason;

  /// 고른 사유의 자세한 사유. 사유를 바꾸면 적은 글자가 새로 고른 줄로 따라간다.
  final _detail = TextEditingController();

  /// 제출을 눌렀으면 준비 중 안내를 경고로 바꿔 보내지 않았음을 알린다.
  var _submitted = false;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  void _submit() {
    // 키보드를 내려 시트 아래의 안내가 가려지지 않게 한다. 적은 글자는 그대로 둔다.
    FocusScope.of(context).unfocus();
    setState(() => _submitted = true);
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: AppSpacing.x7_5,
    children: [
      const AppModalHeader(
        title: '이 밴드에 어떤 문제가 있었나요?',
        subtitle: '해당하는 항목을 하나 선택해 주세요.',
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x2_5,
        children: [
          for (final reason in BandReportReason.values)
            ReportItem(
              key: BandReportSheet.reasonKey(reason),
              label: reason.label,
              selected: _reason == reason,
              onTap: () => setState(() => _reason = reason),
              reasonController: _detail,
              reasonHintText: reason == BandReportReason.etc
                  ? '(필수)구체적인 사유를 자세히 적어 주세요.'
                  : '(선택)구체적인 사유를 입력해 주세요.',
              reasonMaxLength: BandReportSheet.detailMaxLength,
              // 긴 사유를 큰 글자·좁은 화면에서도 자르지 않고 전부 보인다.
              wrapLabel: true,
            ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x4,
        children: [
          // 시안에 없는 안내다. 서버가 밴드 신고를 받기 전까지만 둔다.
          Semantics(
            liveRegion: _submitted,
            child: AppNotice(
              message: '밴드 신고 기능을 준비 중이에요. 입력한 내용은 전송되지 않아요.',
              type: _submitted ? AppNoticeType.warning : AppNoticeType.info,
              // 강조된 다크 시트 바탕과 구분되게 입력칸과 같은 한 단계 진한 바탕을 쓴다.
              backgroundColor: _submitted ? null : context.colors.fillStrong,
            ),
          ),
          ValueListenableBuilder(
            valueListenable: _detail,
            builder: (context, value, _) => AppButton(
              key: BandReportSheet.submitKey,
              label: '신고 제출',
              onPressed: BandReportSheet.canSubmit(_reason, value.text)
                  ? _submit
                  : null,
            ),
          ),
        ],
      ),
    ],
  );
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../models/ticket_role.dart';

/// Figma 2216:136026의 주최자 공유 미리보기. 실제 초대 생성·전송은 하지 않는다.
/// 합성 문구만 제공하므로 실제 공연·연락처·초대 주소를 입력받지 않는다.
class TicketSharingPreview extends StatefulWidget {
  const TicketSharingPreview({
    super.key,
    this.role = TicketRole.outsider,
    this.isCurrent,
    required this.onReturn,
  });

  final TicketRole role;
  final bool Function()? isCurrent;
  final VoidCallback onReturn;

  // 명세 없음: 서버 초대 식별자가 아닌 고정된 비 URL 견본 표시다.
  static const sampleInviteLabel = '초대 견본 · DEMO ONLY';
  // 명세 없음: 공연 데이터와 무관한 합성 공유 문구만 클립보드에 쓴다.
  static const sampleText =
      '[공유 미리보기]\n가상 무대 합동공연\n'
      '$sampleInviteLabel\n'
      '신청할 수 없는 예시 문구입니다.';

  @override
  State<TicketSharingPreview> createState() => _TicketSharingPreviewState();
}

class _TicketSharingPreviewState extends State<TicketSharingPreview> {
  bool _copying = false;
  String? _copyNotice;

  bool get _canPreview =>
      widget.role == TicketRole.organizer && (widget.isCurrent?.call() ?? true);

  Future<void> _copySample() async {
    // 보관된 콜백도 현재 역할을 확인한다. 실제 공유 명령은 존재하지 않는다.
    if (!mounted || !_canPreview || _copying) return;
    setState(() {
      _copying = true;
      _copyNotice = null;
    });
    try {
      await Clipboard.setData(
        const ClipboardData(text: TicketSharingPreview.sampleText),
      );
      if (!mounted || !_canPreview) return;
      setState(() => _copyNotice = '예시 문구를 복사했어요. 실제 신청에는 사용할 수 없어요.');
    } on PlatformException {
      if (!mounted || !_canPreview) return;
      setState(() => _copyNotice = '복사하지 못했어요. 예시 문구 복사를 다시 눌러 주세요.');
    } finally {
      if (mounted) setState(() => _copying = false);
    }
  }

  @override
  void didUpdateWidget(covariant TicketSharingPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.role != widget.role) _copyNotice = null;
  }

  @override
  Widget build(BuildContext context) {
    if (!_canPreview) {
      return const AppNotice(
        key: ValueKey('ticketSharing_denied'),
        message: '주최자만 공유 미리보기를 볼 수 있어요.',
      );
    }

    final styles = context.textStyles;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: AppSpacing.x8),
          const Center(
            child: AppIcon(AppIcons.checkCircleLarge, size: AppSpacing.x8),
          ),
          const SizedBox(height: AppSpacing.x4),
          Text(
            '티켓 신청 공유 미리보기',
            textAlign: TextAlign.center,
            style: styles.title2Bold,
          ),
          const SizedBox(height: AppSpacing.x2),
          const AppNotice(message: '실제 신청 페이지는 만들지 않았어요. 아래 예시 문구만 복사할 수 있어요.'),
          const SizedBox(height: AppSpacing.x8),
          Text('티켓 신청 페이지 초대 견본', style: styles.body1SemiBold),
          const SizedBox(height: AppSpacing.x2),
          Container(
            padding: const EdgeInsets.all(AppSpacing.x3),
            decoration: BoxDecoration(
              color: context.colors.backgroundAlternative,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  TicketSharingPreview.sampleInviteLabel,
                  style: styles.body1Medium,
                ),
                const SizedBox(height: AppSpacing.x3),
                Text('복사될 내용', style: styles.caption1SemiBold),
                const SizedBox(height: AppSpacing.x2),
                const Text(
                  TicketSharingPreview.sampleText,
                  key: ValueKey('ticketSharing_payload'),
                ),
                const SizedBox(height: AppSpacing.x3),
                AppButton(
                  key: const ValueKey('ticketSharing_copy'),
                  label: '예시 문구 복사',
                  onPressed: _copying ? null : _copySample,
                  loading: _copying,
                ),
              ],
            ),
          ),
          if (_copyNotice case final notice?) ...[
            const SizedBox(height: AppSpacing.x2),
            Semantics(
              liveRegion: true,
              child: AppNotice(
                key: const ValueKey('ticketSharing_copyNotice'),
                message: notice,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.x4),
          const AppButton(
            key: ValueKey('ticketSharing_share'),
            label: '링크 공유하기',
            onPressed: null,
            variant: AppButtonVariant.weak,
          ),
          const SizedBox(height: AppSpacing.x2),
          Text(
            '관객 웹과 공유 API가 연결되지 않아 실제 링크 생성과 SNS 전송은 사용할 수 없어요.',
            key: const ValueKey('ticketSharing_shareReason'),
            style: styles.caption1Regular,
          ),
          const SizedBox(height: AppSpacing.x8),
          Text('티켓 신청 페이지 QR', style: styles.body1SemiBold),
          const SizedBox(height: AppSpacing.x2),
          Container(
            padding: const EdgeInsets.all(AppSpacing.x4),
            decoration: BoxDecoration(
              color: context.colors.backgroundAlternative,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: AppIcon(AppIcons.lock)),
                const SizedBox(height: AppSpacing.x2),
                Text('가상 무대 합동공연', style: styles.body1SemiBold),
                const SizedBox(height: AppSpacing.x2),
                Text(
                  '실제 신청 주소가 없어 QR을 만들지 않았어요. 이미지 저장과 QR 공유도 사용할 수 없어요.',
                  key: const ValueKey('ticketSharing_qrReason'),
                  style: styles.caption1Regular,
                ),
                const SizedBox(height: AppSpacing.x3),
                const Wrap(
                  spacing: AppSpacing.x2,
                  runSpacing: AppSpacing.x2,
                  children: [
                    AppButton(
                      key: ValueKey('ticketSharing_saveQr'),
                      label: '이미지 저장',
                      onPressed: null,
                      variant: AppButtonVariant.weak,
                      size: AppButtonSize.medium,
                    ),
                    AppButton(
                      key: ValueKey('ticketSharing_shareQr'),
                      label: '공유하기',
                      onPressed: null,
                      variant: AppButtonVariant.weak,
                      size: AppButtonSize.medium,
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.x8),
          AppButton(
            key: const ValueKey('ticketSharing_return'),
            label: '합동공연 페이지로 돌아가기',
            onPressed: widget.onReturn,
            variant: AppButtonVariant.weak,
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_tag.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import 'ticket_application_link.dart';
import 'ticket_price_format.dart';

/// Figma 2216:135672·135738. 명단을 열기 전에는 공개 주소와 서버 집계만 사용한다.
class TicketSalesCard extends ConsumerWidget {
  const TicketSalesCard({
    super.key,
    required this.page,
    required this.uri,
    this.onManage,
    this.onRecreate,
    this.busy = false,
  });

  final LiveTicketPage page;
  final Uri? uri;
  final VoidCallback? onManage;
  final VoidCallback? onRecreate;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = context.textStyles;
    final colors = context.colors;
    final caption = text.caption1Regular.copyWith(
      color: colors.labelAlternative,
    );
    final address = uri;
    final closed = page.status == TicketSalesStatus.closed;
    final selling = page.status == TicketSalesStatus.open;
    final (status, headline) = switch (page.status) {
      TicketSalesStatus.open when page.remainingCount == 0 => (
        '매진',
        '남은 자리가 없어요',
      ),
      TicketSalesStatus.open => ('판매 중', '관객 신청을 받고 있어요'),
      TicketSalesStatus.paused => ('일시중지', '신청을 잠시 멈췄어요'),
      TicketSalesStatus.closed => ('판매 마감', '신청이 마감됐어요'),
    };
    final view = AppButton(
      key: const ValueKey('concertTicket_view'),
      label: '티켓 신청 페이지 보기',
      size: AppButtonSize.medium,
      variant: AppButtonVariant.weak,
      onPressed: busy || address == null
          ? null
          : () => openTicketApplication(context, ref, address),
    );
    final action = closed
        ? onRecreate == null
              ? null
              : AppButton(
                  key: const ValueKey('liveTicketSales_recreate'),
                  label: '다시 만들기',
                  size: AppButtonSize.medium,
                  onPressed: busy ? null : onRecreate,
                )
        : Builder(
            builder: (button) => AppButton(
              key: const ValueKey('concertTicket_share'),
              label: '링크 공유하기',
              size: AppButtonSize.medium,
              onPressed: busy || address == null
                  ? null
                  : () => shareTicketApplication(button, ref, address),
            ),
          );
    return Column(
      key: const ValueKey('concertTicket_published'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x1,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.x4,
            AppSpacing.x2_5,
            AppSpacing.x4,
            AppSpacing.x5,
          ),
          decoration: BoxDecoration(
            border: Border.all(color: colors.lineStrong),
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: AppSpacing.x2,
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: AppSpacing.x2,
                      runSpacing: AppSpacing.x1,
                      children: [
                        Text('티켓 판매', style: text.body1SemiBold),
                        AppTag(
                          label: status,
                          style: selling
                              ? AppTagStyle.filled
                              : AppTagStyle.neutral,
                          backgroundColor: selling
                              ? colors.selectionBackground
                              : null,
                        ),
                      ],
                    ),
                  ),
                  if (onManage != null)
                    AppButton(
                      key: const ValueKey('liveTicketSales_manage'),
                      label: '판매 관리',
                      size: AppButtonSize.small,
                      variant: AppButtonVariant.weak,
                      loading: busy,
                      onPressed: busy ? null : onManage,
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.x1_5),
              AppStepProgress(current: closed ? 3 : 2, total: 3, compact: true),
              const SizedBox(height: AppSpacing.x5),
              Text(headline, style: text.body1SemiBold),
              const SizedBox(height: AppSpacing.x1),
              Text(
                '신청 ${page.appliedCount}매 | 입금 확인 ${page.paidCount}매 | 남은 자리 ${page.remainingCount}석',
                style: caption,
              ),
              const SizedBox(height: AppSpacing.x4),
              if (address == null)
                const Padding(
                  padding: EdgeInsets.only(bottom: AppSpacing.x2),
                  child: AppNotice(
                    message: '신청 주소를 확인할 수 없어요. 티켓 정보를 다시 불러와 주세요.',
                  ),
                ),
              if (action == null)
                view
              else
                LayoutBuilder(
                  builder: (context, constraints) {
                    // 버튼 문구가 생략되지 않게 좁은 화면이나 큰 글씨에서는 두 줄로 배치한다.
                    final scale =
                        MediaQuery.textScalerOf(context)
                            .scale(text.body1Regular.fontSize!) /
                        text.body1Regular.fontSize!;
                    if (constraints.maxWidth < 284 * scale) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: AppSpacing.x2,
                        children: [view, action],
                      );
                    }
                    return Row(
                      spacing: AppSpacing.x2,
                      children: [
                        Expanded(flex: 53, child: view),
                        Expanded(flex: 47, child: action),
                      ],
                    );
                  },
                ),
            ],
          ),
        ),
        if (!closed)
          Text(
            '공연 일시(${ticketClosingTime(page.autoClosesAt)})가 지나면 자동으로 마감돼요.',
            style: caption,
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_sales_status.dart';
import 'ticket_price_format.dart';

/// Figma 2216:135879. 메뉴와 확인 창은 선택 결과만 돌려주고 쓰기는 화면에서 수행한다.
Future<TicketSalesAction?> showTicketSalesMenu(
  BuildContext context,
  LiveTicketPage page,
) => showAppBottomSheet<TicketSalesAction>(
  context,
  backgroundColor: context.colors.raisedSurface,
  scrollable: true,
  builder: (context) {
    final text = context.textStyles;
    final colors = context.colors;
    final paused = page.status == TicketSalesStatus.paused;
    Widget option(TicketSalesAction action, String title, String help) =>
        InkWell(
          key: ValueKey('liveTicketSales_${action.name}'),
          onTap: () {
            if (ModalRoute.isCurrentOf(context) == true) {
              Navigator.pop(context, action);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x1_5),
            child: Row(
              spacing: AppSpacing.x2_5,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: AppSpacing.x1,
                    children: [
                      Text(
                        title,
                        style: text.title2SemiBold.copyWith(
                          color: action == TicketSalesAction.close
                              ? colors.statusDestructive
                              : colors.labelNormal,
                        ),
                      ),
                      Text(
                        help,
                        style: text.caption1Regular.copyWith(
                          color: colors.labelAlternative,
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.x2_5),
                  child: RotatedBox(
                    quarterTurns: 2,
                    child: AppIcon(
                      AppIcons.arrowBack,
                      color: colors.labelSupporting,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const AppModalHeader(title: '판매 관리'),
        const SizedBox(height: AppSpacing.x4),
        if (paused)
          option(TicketSalesAction.resume, '신청 재개', '관객이 다시 티켓을 신청할 수 있어요.')
        else
          option(TicketSalesAction.pause, '신청 일시중지', '잠시 멈추고 언제든 다시 열 수 있어요.'),
        const SizedBox(height: AppSpacing.x5),
        option(TicketSalesAction.close, '신청 마감', '마감하면 다시 열 수 없어요.'),
        const SizedBox(height: AppSpacing.x5),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2_5,
          ),
          decoration: BoxDecoration(
            color: colors.fillStrong,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Text(
            '공연 일시(${ticketClosingTime(page.autoClosesAt)}) 이후 자동 마감돼요.\n신청 페이지 내용은 수정할 수 없어요.',
            style: text.body1Regular,
          ),
        ),
        const SizedBox(height: AppSpacing.x4),
        AppButton(
          label: '닫기',
          variant: AppButtonVariant.weak,
          onRaisedSurface: true,
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  },
);

Future<bool> confirmSalesChange(
  BuildContext context,
  TicketSalesAction action,
) {
  final pause = action == TicketSalesAction.pause;
  return showAppDialog(
    context,
    raisedSurface: true,
    adaptiveLayout: true,
    title: pause ? '신청을 잠시 멈출까요?' : '신청을 마감할까요?',
    message: pause ? '언제든 다시 열 수 있어요.' : '마감 후에는 새 링크로 다시 만들 수 있어요.',
    notice:
        '${pause ? '관객 페이지에 신청 불가 안내가 보여요.' : '관객이 더 이상 신청할 수 없어요.'}\n이미 신청한 관객의 티켓은 그대로예요.\n입금 확인은 계속할 수 있어요.',
    confirmLabel: pause ? '멈추기' : '마감하기',
    cancelLabel: '취소',
  );
}

Future<bool> confirmRecreate(
  BuildContext context,
  LiveTicketPage page,
) => showAppDialog(
  context,
  raisedSurface: true,
  adaptiveLayout: true,
  title: '신청 페이지를 다시 만들까요?',
  // 서버 /recreate 계약상 기존 링크는 만료된다. 시안의 '같은 링크' 안내를 쓰지 않는다.
  notice:
      '이전 링크가 만료되고 기존 신청과 입금 내역은 새 페이지로 옮겨지지 않아요.\n현재 신청 ${page.appliedCount}매 · 입금 확인 ${page.paidCount}매',
  confirmLabel: '만들기',
  cancelLabel: '취소',
);

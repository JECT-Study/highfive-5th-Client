import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/error/app_exception.dart';
import '../features/ticketing/models/ticket_sales_status.dart';
import '../features/ticketing/presentation/providers/live_ticket_page_providers.dart';
import '../features/ticketing/presentation/view_models/live_ticket_page_view_model.dart';
import '../features/ticketing/presentation/widgets/ticket_application_link.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/error_view.dart';
import '../shared/widgets/loading_view.dart';

/// 홈에는 공유 주소를 보관하지 않는다. 시트를 열 때 현재 세션으로 신청 페이지를 다시 확인한다.
Future<void> showLiveHomeTicketQr(
  BuildContext context, {
  required int concertId,
  required String title,
  required Uri? Function(String slug) applicationUriFor,
}) async {
  if (ModalRoute.of(context)?.isCurrent != true) return;
  final scope = ProviderScope.containerOf(context, listen: false);
  final owner = scope.read(liveTicketSessionProvider);
  if (owner == null) return;
  final provider = liveTicketPageProvider(concertId);
  scope.invalidate(provider);

  // 백그라운드에서 다른 팀원이 판매를 마감하거나 신청 페이지를 다시 만들 수 있다.
  final lifecycle = AppLifecycleListener(
    onRestart: () {
      if (context.mounted &&
          identical(owner, scope.read(liveTicketSessionProvider))) {
        scope.invalidate(provider);
      }
    },
  );
  (int, String)? displayed;
  try {
    await showAppBottomSheet<void>(
      context,
      scrollable: true,
      builder: (sheet) {
        void close() {
          if (sheet.mounted && ModalRoute.isCurrentOf(sheet) == true) {
            Navigator.pop(sheet);
          }
        }

        Widget discard() {
          WidgetsBinding.instance.addPostFrameCallback((_) => close());
          return const SizedBox.shrink();
        }

        return Consumer(
          builder: (_, ref, _) {
            if (!identical(owner, ref.watch(liveTicketSessionProvider))) {
              return discard();
            }
            final state = ref.watch(provider);
            if (state.isLoading) return const LoadingView();
            final page = state.asData?.value;
            final denied = switch (state.error) {
              ApiException(statusCode: 401 || 403 || 404) => true,
              _ => false,
            };
            if (denied ||
                (!state.hasError &&
                    (page == null || page.status != TicketSalesStatus.open))) {
              if (displayed != null) return discard();
              return ErrorView(
                message: denied
                    ? '이 공연의 티켓 신청 QR을 볼 수 없어요.'
                    : '현재 티켓 신청을 받고 있지 않아요.',
                actionLabel: '닫기',
                onAction: close,
              );
            }
            final uri = page == null ? null : applicationUriFor(page.slug);
            if (page == null || uri == null) {
              return ErrorView(
                message: '티켓 신청 주소를 확인하지 못했어요.',
                actionLabel: '다시 시도',
                actionKey: const ValueKey('homeTicketQr_retry'),
                onAction: () => ref.invalidate(provider),
              );
            }
            // 열려 있던 QR의 주소를 다른 티켓 주소로 조용히 바꾸지 않는다.
            final identity = (page.ticketPageId, page.slug);
            if (displayed != null && displayed != identity) return discard();
            displayed = identity;
            return TicketApplicationLinkPanel(
              key: ValueKey(uri),
              uri: uri,
              page: page,
              concertTitle: page.concertTitle ?? title,
              onClose: close,
            );
          },
        );
      },
    );
  } finally {
    lifecycle.dispose();
  }
}

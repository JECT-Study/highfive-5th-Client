import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../models/ticket_role.dart';
import '../../models/ticket_sales_status.dart';
import '../view_models/ticket_sales_view_model.dart';

class TicketSalesSection extends ConsumerStatefulWidget {
  const TicketSalesSection({super.key, required this.scope});

  final TicketSalesScope scope;

  @override
  ConsumerState<TicketSalesSection> createState() => _TicketSalesSectionState();
}

class _TicketSalesSectionState extends ConsumerState<TicketSalesSection>
    with WidgetsBindingObserver {
  bool _confirming = false;
  ModalRoute<bool>? _dialogRoute;

  bool get _authorized =>
      widget.scope.actor ==
      (
        concertId: ticketPreviewConcertId,
        actorId: ticketPreviewActorId,
        role: TicketRole.organizer,
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _authorized) {
      ref.read(ticketSalesProvider(widget.scope).notifier).refresh();
    }
  }

  Future<void> _change(TicketSalesAction action) async {
    if (_confirming || !_authorized) return;
    final scope = widget.scope;
    final model = ref.read(ticketSalesProvider(scope).notifier);
    if (!model.canManage) return;
    if (action == TicketSalesAction.resume) {
      model.change(action);
      return;
    }
    setState(() => _confirming = true);
    final pause = action == TicketSalesAction.pause;
    try {
      final confirmed = await _showScopedDialog(
        title: pause ? '신청을 잠시 멈출까요?' : '신청을 마감할까요?',
        message: pause
            ? '언제든 다시 열 수 있어요. 이미 신청한 티켓은 그대로예요.'
            : '이 페이지에서는 더 신청할 수 없어요. 기존 신청은 그대로예요.',
        confirmLabel: pause ? '멈추기' : '마감',
      );
      if (mounted && scope == widget.scope && confirmed) model.change(action);
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<void> _previewRecreate() async {
    if (_confirming ||
        !_authorized ||
        !ref.read(ticketSalesProvider(widget.scope).notifier).canManage ||
        ref.read(ticketSalesProvider(widget.scope)) !=
            TicketSalesStatus.closed) {
      return;
    }
    setState(() => _confirming = true);
    try {
      await _showScopedDialog(
        title: '신청 페이지를 다시 만들까요?',
        message: '확인창 미리보기예요.\n닫아도 마감 상태는 유지돼요.\n새 페이지·실제 링크는 만들지 않아요.',
        confirmLabel: '확인',
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  Future<bool> _showScopedDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    try {
      return await showDialog<bool>(
            context: context,
            useRootNavigator: false,
            barrierColor: context.colors.materialDimmer,
            builder: (dialogContext) {
              _dialogRoute = ModalRoute.of<bool>(dialogContext);
              return AppDialog(
                title: title,
                message: message,
                cancelLabel: '취소',
                confirmLabel: confirmLabel,
              );
            },
          ) ??
          false;
    } finally {
      _dialogRoute = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_authorized) return const SizedBox.shrink();
    final provider = ticketSalesProvider(widget.scope);
    ref.listen(provider, (previous, next) {
      if (previous != TicketSalesStatus.closed &&
          next == TicketSalesStatus.closed) {
        final dialog = _dialogRoute;
        if (dialog != null && dialog.isCurrent) dialog.navigator?.pop(false);
      }
    });
    final status = ref.watch(provider);
    if (status == null) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        Text('판매 관리', style: context.textStyles.title1Bold),
        Text(switch (status) {
          TicketSalesStatus.open => '신청을 받고 있어요',
          TicketSalesStatus.paused => '신청이 일시중지되었어요',
          TicketSalesStatus.closed => '신청이 마감되었어요',
        }, key: ValueKey(status)),
        if (status != TicketSalesStatus.closed) ...[
          AppButton(
            key: const ValueKey('sales_toggle'),
            label: status == TicketSalesStatus.open ? '신청 일시중지' : '신청 재개하기',
            onPressed: _confirming
                ? null
                : () => _change(
                    status == TicketSalesStatus.open
                        ? TicketSalesAction.pause
                        : TicketSalesAction.resume,
                  ),
          ),
          AppButton(
            key: const ValueKey('sales_close'),
            label: '신청 마감하기',
            variant: AppButtonVariant.weak,
            onPressed: _confirming
                ? null
                : () => _change(TicketSalesAction.close),
          ),
        ] else ...[
          const AppNotice(
            message: '마감한 페이지는 다시 열리지 않아요. 새 페이지 생성은 아직 연결되지 않았어요.',
          ),
          AppButton(
            key: const ValueKey('sales_recreate_preview'),
            label: '다시 만들기 미리보기',
            variant: AppButtonVariant.weak,
            onPressed: _confirming ? null : _previewRecreate,
          ),
        ],
      ],
    );
  }
}

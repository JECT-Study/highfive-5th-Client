import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_preview_concert.dart';
import '../providers/live_ticket_page_providers.dart';
import '../view_models/live_ticket_page_view_model.dart';
import '../view_models/live_ticket_sales_view_model.dart';
import '../widgets/concert_ticket_create_form.dart';
import '../widgets/ticket_application_link.dart';

/// 공연 탭이 사라지거나 권한·일정이 바뀌면 미리보기 아래에 있는 폼까지 폐기한다.
void discardTicketEditor(Route<void>? route) {
  if (route == null) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (route.isActive) route.navigator?.removeRoute(route);
  });
}

/// 개설·재개설은 한 화면에서 작성하고 재조회에 성공한 공개 주소만 공유한다.
class TicketEditorView extends ConsumerStatefulWidget {
  const TicketEditorView({
    super.key,
    required this.concertId,
    required this.concertStart,
    required this.concert,
    required this.concertTitle,
    required this.concertPlace,
    required this.venueMap,
    required this.loadPreviewBands,
    required this.onSubmit,
    this.original,
    required this.applicationUriFor,
    this.onForbidden,
  });

  final int concertId;
  final DateTime concertStart;
  final TicketPreviewConcert concert;
  final String? concertTitle;
  final String? concertPlace;
  final Widget venueMap;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;
  final Future<bool> Function(LiveTicketPageDraft) onSubmit;
  final LiveTicketPage? original;
  final Uri? Function(String slug) applicationUriFor;
  final ValueChanged<String>? onForbidden;

  @override
  ConsumerState<TicketEditorView> createState() => _TicketEditorViewState();
}

class _TicketEditorViewState extends ConsumerState<TicketEditorView> {
  late final _repository = ref.read(liveTicketPageRepositoryProvider);
  late final _session = ref.read(liveTicketSessionProvider);
  bool _saving = false;
  bool _discarded = false;
  String? _error;
  LiveTicketPage? _created;

  bool get _sameSession =>
      identical(_repository, ref.read(liveTicketPageRepositoryProvider)) &&
      identical(_session, ref.read(liveTicketSessionProvider));

  void _discard() {
    if (_discarded) return;
    _discarded = true;
    discardTicketEditor(ModalRoute.of<void>(context));
  }

  Future<void> _submit(LiveTicketPageDraft draft) async {
    if (!mounted ||
        _saving ||
        _discarded ||
        _created != null ||
        !_sameSession) {
      return;
    }
    final provider = liveTicketPageProvider(widget.concertId);
    final state = ref.read(provider);
    if (state.isLoading ||
        state.hasError ||
        !identical(state.asData?.value, widget.original)) {
      setState(_discard);
      return;
    }
    if (!widget.concertStart.isAfter(DateTime.now())) {
      widget.onForbidden?.call('이미 시작한 공연은 티켓을 열 수 없어요.');
      setState(_discard);
      return;
    }
    setState(() {
      _error = null;
      _saving = true;
    });
    try {
      final saved = await widget.onSubmit(draft);
      if (!mounted || !_sameSession) return;
      final latest = ref.read(provider).asData?.value;
      // 요청 후 조회가 실패해도 쓰기를 반복하지 않고 원래 화면의 조회 재시도를 쓴다.
      if (!saved ||
          latest == null ||
          latest.slug == widget.original?.slug ||
          widget.applicationUriFor(latest.slug) == null) {
        _discard();
      } else {
        _created = latest;
      }
    } catch (error) {
      if (!mounted || !_sameSession) return;
      _error = switch (error) {
        ApiException(code: 'AUTH_005') => '주최 밴드 대표자만 티켓을 열 수 있어요.',
        ApiException(code: 'CONCERT_001') => '공연을 찾을 수 없어요.',
        ApiException(code: 'TICKET_002') => '공연 기본 정보에서 날짜와 시작 시간을 먼저 정해 주세요.',
        ApiException(code: 'TICKET_003') => '이미 시작한 공연은 티켓을 열 수 없어요.',
        ApiException(code: 'TICKET_004') => '문의 전화번호 또는 링크를 입력해 주세요.',
        ApiException(code: 'TICKET_005' || 'TICKET_006') =>
          '취소 마감은 지금부터 공연 시작 사이로 선택해 주세요.',
        ApiException(code: 'COMMON_004') ||
        FormatException() => '입력한 티켓 정보를 다시 확인해 주세요.',
        _ => '티켓을 열지 못했어요. 잠시 후 다시 시도해 주세요.',
      };
      if (error case ApiException(code: 'AUTH_005' || 'TICKET_003')) {
        widget.onForbidden?.call(_error!);
        _discard();
      } else if (ref.read(provider).hasError) {
        _discard();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(liveTicketPageProvider(widget.concertId));
    final repository = ref.watch(liveTicketPageRepositoryProvider);
    final session = ref.watch(liveTicketSessionProvider);
    if (widget.original != null) {
      ref.watch(liveTicketSalesProvider(widget.concertId));
    }
    final created = _created;
    final current = state.asData?.value;
    if (_discarded ||
        !identical(_session, session) ||
        !identical(_repository, repository) ||
        (!_saving &&
            (state.hasError ||
                state.isLoading ||
                (created == null
                    ? !identical(current, widget.original)
                    : current?.ticketPageId != created.ticketPageId ||
                          current?.slug != created.slug)))) {
      _discard();
      return const SizedBox.shrink();
    }

    void close() {
      if (!_saving && ModalRoute.isCurrentOf(context) == true) {
        Navigator.of(context).pop();
      }
    }

    if (created != null) {
      return Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.x5,
              AppSpacing.x8 + AppSpacing.x8,
              AppSpacing.x5,
              AppSpacing.x7_5,
            ),
            child: TicketApplicationLinkPanel(
              uri: widget.applicationUriFor(created.slug)!,
              page: created,
              concertTitle: created.concertTitle ?? widget.concertTitle,
              created: true,
              onClose: close,
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: ConcertTicketCreateForm(
        concertStart: widget.concertStart,
        concertTitle: widget.concertTitle,
        concertPlace: widget.concertPlace,
        concert: widget.concert,
        venueMap: widget.venueMap,
        loadPreviewBands: widget.loadPreviewBands,
        submitting: _saving,
        submitLabel: widget.original == null ? '신청 링크 생성하기' : '새 링크로 다시 만들기',
        onSubmit: _submit,
        errorMessage: _error,
        onCancel: close,
      ),
    );
  }
}

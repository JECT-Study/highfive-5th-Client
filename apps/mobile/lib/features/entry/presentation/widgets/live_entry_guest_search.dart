import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_notice.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/qr/qr_list_card.dart';
import '../../../../shared/widgets/show/entry_attendee_row.dart';
import '../view_models/live_entry_view_model.dart';

class LiveEntryGuestSearch extends StatefulWidget {
  const LiveEntryGuestSearch({
    super.key,
    required this.state,
    required this.vm,
    required this.busy,
  });

  final LiveEntryState state;
  final LiveEntryViewModel vm;
  final bool busy;

  @override
  State<LiveEntryGuestSearch> createState() => _LiveEntryGuestSearchState();
}

class _LiveEntryGuestSearchState extends State<LiveEntryGuestSearch> {
  late final _queryController = TextEditingController(text: widget.state.query);
  int? _selectedId;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  void _search() {
    if (widget.busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _selectedId = null);
    widget.vm.search(_queryController.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final query = _queryController.text.trim();
    final showResults = query.isNotEmpty && query == state.query;
    final results = state.results.asData?.value;
    final selected = results
        ?.where((r) => r.bookingId == _selectedId)
        .firstOrNull;
    final style = context.textStyles;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        Text('관객 찾기', style: style.title2Bold),
        AppTextField(
          controller: _queryController,
          hintText: '예매자 이름, 입금자명 또는 휴대폰 끝 4자리',
          enabled: !widget.busy,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          onChanged: (value) {
            setState(() => _selectedId = null);
            if (value.trim().isEmpty) widget.vm.search('');
          },
        ),
        AppButton(
          key: const ValueKey('live_entry_search'),
          label: '검색',
          variant: AppButtonVariant.weak,
          onPressed: widget.busy || query.isEmpty ? null : _search,
        ),
        if (showResults && state.results.isLoading)
          const LinearProgressIndicator()
        else if (showResults && state.results.hasError)
          const AppNotice(message: '명단을 불러오지 못했어요. 다시 검색해 주세요.')
        else if (showResults && results != null) ...[
          if (results.isEmpty)
            const AppNotice(message: '일치하는 신청이 없어요. 이름이나 휴대폰 끝 4자리를 확인해 주세요.'),
          if (selected != null) ...[
            Text('입장 정보 확인', style: style.title2Bold),
            QrListCard(
              rows: [
                (label: '신청 번호', value: '${selected.bookingId}'),
                (label: '신청자', value: selected.name),
                if (selected.depositorName case final name?)
                  (label: '입금자', value: name),
                (label: '연락처 끝 4자리', value: selected.phoneLast4),
                (label: '신청 매수', value: '${selected.quantity}매'),
                (
                  label: '남은 인원',
                  value: selected.remainingCount == null
                      ? '미제공'
                      : '${selected.remainingCount}명',
                ),
                (label: '신청 상태', value: _bookingStatus(selected.status)),
                if (selected.status == 'ONSITE' && selected.amount != null)
                  (label: '신청 전체 입금액', value: '${selected.amount}원'),
                if (selected.invitedBandName case final band?)
                  (label: '초대 밴드', value: band),
              ],
            ),
            if (selected.status == 'ONSITE')
              const AppNotice(
                key: ValueKey('live_entry_onsite_payment'),
                message: '첫 입장을 처리하면 신청 전체가 입금 확인돼요. 전체 금액이 입금됐는지 확인해 주세요.',
              ),
            AppButton(
              key: const ValueKey('live_entry_confirm'),
              label: selected.status == 'ONSITE'
                  ? '입금 확인 후 1명 입장'
                  : '이 신청에서 1명 입장',
              onPressed: widget.busy || !selected.canEnter
                  ? null
                  : () {
                      setState(() => _selectedId = null);
                      widget.vm.enterBooking(selected.bookingId);
                    },
            ),
            AppButton(
              key: const ValueKey('live_entry_cancel'),
              variant: AppButtonVariant.weak,
              label: '검색 결과로 돌아가기',
              onPressed: () => setState(() => _selectedId = null),
            ),
          ] else
            for (final guest in results)
              EntryAttendeeRow(
                key: ValueKey('live_entry_guest_${guest.bookingId}'),
                name: guest.name,
                phone: '끝 ${guest.phoneLast4}',
                details: [
                  '신청 ${guest.bookingId}',
                  if (guest.depositorName case final name?) '입금자 $name',
                  _bookingStatus(guest.status),
                  '${guest.quantity}매',
                  liveEntryRemaining(guest.remainingCount),
                  ?guest.invitedBandName,
                ],
                enterLabel: guest.canEnter ? '입장 확인' : '입장 불가',
                onEnter: widget.busy || !guest.canEnter
                    ? null
                    : () => setState(() => _selectedId = guest.bookingId),
                detailTooltip: '신청 ${guest.bookingId} 자세히 보기',
                onDetail: widget.busy
                    ? null
                    : () => setState(() => _selectedId = guest.bookingId),
              ),
        ],
      ],
    );
  }
}

String _bookingStatus(String status) => switch (status) {
  'PAYMENT_PENDING' => '입금 대기',
  'PAID' => '입금 확인',
  'ONSITE' => '현장 신청',
  'ENTERED' => '입장 처리됨',
  'CANCELED' => '신청 취소',
  _ => '상태 확인 필요',
};

String liveEntryRemaining(int? count) =>
    count == null ? '잔여 인원 미제공' : '잔여 $count명';

import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/show/entry_attendee_row.dart';
import '../../models/entry_ticket.dart';

/// Layout: 검색 입력 → 실제 신청 건수 → 상태와 관객 행. 선택은 조회만 한다.
class EntryNameSearch extends StatefulWidget {
  const EntryNameSearch({
    super.key,
    required this.query,
    required this.matches,
    required this.onChanged,
    required this.onSelect,
  });

  final String query;
  final List<EntrySearchRow> matches;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSelect;

  @override
  State<EntryNameSearch> createState() => _EntryNameSearchState();
}

class _EntryNameSearchState extends State<EntryNameSearch> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(EntryNameSearch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_controller.text != widget.query) {
      _controller.value = TextEditingValue(
        text: widget.query,
        selection: TextSelection.collapsed(offset: widget.query.length),
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hasQuery = widget.query.trim().isNotEmpty;
    return Column(
      key: const ValueKey('entry_search'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x4,
      children: [
        AppTextField(
          key: const ValueKey('entry_search_query'),
          controller: _controller,
          hintText: '예매자 이름으로 검색',
          textInputAction: TextInputAction.search,
          onChanged: widget.onChanged,
        ),
        Text(
          hasQuery ? '검색 결과 ${widget.matches.length}건' : '찾을 예매자의 이름을 입력해 주세요.',
          key: ValueKey(
            hasQuery ? 'entry_search_count' : 'entry_search_initial',
          ),
          style: context.textStyles.body1Medium.copyWith(
            color: context.colors.labelNormal,
          ),
        ),
        if (hasQuery && widget.matches.isEmpty)
          const Text('일치하는 예매자가 없어요.', key: ValueKey('entry_search_empty')),
        for (final row in widget.matches)
          Column(
            key: ValueKey('entry_search_booking_${row.booking.id}'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: AppSpacing.x2,
            children: [
              Text(
                _status(row),
                key: ValueKey('entry_search_status_${row.booking.id}'),
                style: context.textStyles.body1Medium.copyWith(
                  color: context.colors.labelNormal,
                ),
              ),
              Text(
                '합성 신청 ${row.booking.id}',
                key: ValueKey('entry_search_identity_${row.booking.id}'),
                style: context.textStyles.body1Regular.copyWith(
                  color: context.colors.labelAlternative,
                ),
              ),
              EntryAttendeeRow(
                name: row.booking.name,
                phone: '가짜 ${row.booking.phoneSuffix}',
                details: [
                  '${row.quantity}매',
                  '잔여 ${row.remaining}명',
                  row.booking.band,
                ],
                enterLabel: '${row.remaining}명',
                onEnter: row.result.verdict == EntryVerdict.ready
                    ? () => widget.onSelect(row.booking.id)
                    : null,
                detailTooltip:
                    '${row.booking.id} · 가짜 ${row.booking.phoneSuffix} 신청 확인',
                onDetail: () => widget.onSelect(row.booking.id),
              ),
            ],
          ),
      ],
    );
  }

  static String _status(EntrySearchRow row) => switch (row.result.verdict) {
    EntryVerdict.ready =>
      row.remaining < row.quantity ? '부분 입장 · 1매씩 확인' : '입금 확인 · 입장 전',
    EntryVerdict.duplicate => '입장 완료',
    EntryVerdict.expired => '만료 · 확인 필요',
    EntryVerdict.cancelled => '취소 · 환불 필요 여부 확인',
    EntryVerdict.unpaid => '입금 대기 · 입금 확인 필요',
    EntryVerdict.denied => '입장 처리 권한 없음',
    EntryVerdict.wrongConcert => '다른 공연',
    EntryVerdict.unknown => '등록 확인 필요',
    EntryVerdict.admitted => '입장 완료',
  };
}

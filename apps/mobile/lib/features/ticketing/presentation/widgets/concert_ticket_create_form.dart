import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../models/live_ticket_page.dart';

/// 계좌와 연락처 초안은 현재 폼의 수명 동안만 보관한다.
class ConcertTicketCreateForm extends StatefulWidget {
  const ConcertTicketCreateForm({
    super.key,
    required this.submitting,
    required this.onSubmit,
    this.concertStart,
    this.submitLabel = '티켓 신청 페이지 만들기',
  });

  final bool submitting;
  final ValueChanged<LiveTicketPageDraft> onSubmit;
  final DateTime? concertStart;
  final String submitLabel;

  @override
  State<ConcertTicketCreateForm> createState() =>
      _ConcertTicketCreateFormState();
}

class _ConcertTicketCreateFormState extends State<ConcertTicketCreateForm> {
  static const _kst = Duration(hours: 9);
  final _form = GlobalKey<FormState>();
  final _text = <String, String>{};
  bool _free = false;
  bool _policy = false;
  DateTime? _deadline;

  String _value(String field) => _text[field]?.trim() ?? '';

  String? _optional(String field) =>
      _value(field).isEmpty ? null : _value(field);

  bool _positiveInt(String text) {
    final number = int.tryParse(text);
    return RegExp(r'^[0-9]+$').hasMatch(text) &&
        number != null &&
        number > 0 &&
        number <= 2147483647;
  }

  String? _validate(String field) {
    final value = _value(field);
    switch (field) {
      case 'price':
        if (!_free && !_positiveInt(value)) return '1원 이상의 가격을 입력해 주세요.';
      case 'salesLimit':
        if (!_positiveInt(value)) return '판매할 티켓 수를 1장 이상 입력해 주세요.';
      case 'bankName':
      case 'accountHolder':
        if (value.isEmpty || value.length > 30) return '1~30자로 입력해 주세요.';
      case 'accountNumber':
        if (!RegExp(r'^[0-9-]{1,30}$').hasMatch(value)) {
          return '계좌번호는 숫자와 하이픈으로 30자까지 입력해 주세요.';
        }
      case 'contactPhone':
        if (value.isEmpty && _value('contactLink').isEmpty) {
          return '문의 전화번호 또는 링크를 하나 이상 입력해 주세요.';
        }
        if (value.isNotEmpty && !RegExp(r'^[0-9-]{8,20}$').hasMatch(value)) {
          return '전화번호는 숫자와 하이픈으로 8~20자를 입력해 주세요.';
        }
      case 'contactLink':
        if (value.isNotEmpty) {
          final uri = Uri.tryParse(value);
          if (value.length > 500 ||
              RegExp(r'[\s\x00-\x1F\x7F]').hasMatch(value) ||
              uri == null ||
              !uri.hasAuthority ||
              uri.host.isEmpty ||
              (uri.scheme != 'https' && uri.scheme != 'http')) {
            return 'http 또는 https로 시작하는 링크를 500자 이내로 입력해 주세요.';
          }
        }
      case 'intro':
      case 'notice':
        if (value.length > 2000) return '2,000자 이내로 입력해 주세요.';
      case 'cancelDeadline':
        final deadline = _deadline;
        if (deadline != null &&
            (!deadline.isAfter(DateTime.now()) ||
                (widget.concertStart != null &&
                    deadline.isAfter(widget.concertStart!)))) {
          return '지금 이후부터 공연 시작 시각까지 선택해 주세요.';
        }
      case 'policy':
        if (!_policy) return '환불 규정과 티켓 안내를 확인해 주세요.';
    }
    return null;
  }

  void _submit() {
    if (widget.submitting) return;
    final errors = _form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      Scrollable.ensureVisible(errors.first.context, alignment: 0.2);
      return;
    }
    FocusScope.of(context).unfocus();
    widget.onSubmit(
      LiveTicketPageDraft(
        price: _free ? null : int.parse(_value('price')),
        salesLimit: int.parse(_value('salesLimit')),
        cancelDeadline: _deadline,
        bankName: _value('bankName'),
        accountNumber: _value('accountNumber'),
        accountHolder: _value('accountHolder'),
        contactPhone: _optional('contactPhone'),
        contactLink: _optional('contactLink'),
        intro: _optional('intro'),
        notice: _optional('notice'),
        policyConfirmed: _policy,
      ),
    );
  }

  String _deadlineLabel(DateTime instant) {
    final seoul = instant.toUtc().add(_kst);
    String pad(int value) => value.toString().padLeft(2, '0');
    return '${seoul.year}.${pad(seoul.month)}.${pad(seoul.day)} ${pad(seoul.hour)}:${pad(seoul.minute)} (한국 시간)';
  }

  Future<void> _pickDeadline() async {
    final now = DateTime.now().toUtc();
    final start = widget.concertStart;
    if (start != null && !start.isAfter(now)) return;
    final today = now.add(_kst);
    final lastDay = start?.toUtc().add(_kst);
    final first = DateTime(today.year, today.month, today.day);
    final last = lastDay == null
        ? DateTime(9999, 12, 31)
        : DateTime(lastDay.year, lastDay.month, lastDay.day);
    final existing = _deadline?.add(_kst) ?? today;
    final initial = DateTime(existing.year, existing.month, existing.day);
    final day = await showDatePicker(
      context: context,
      useRootNavigator: false,
      helpText: '취소 마감일 (한국 시간)',
      cancelText: '취소',
      confirmText: '다음',
      firstDate: first,
      lastDate: last,
      initialDate: initial.isBefore(first) || initial.isAfter(last)
          ? first
          : initial,
    );
    if (day == null || !mounted || widget.submitting) return;
    final time = await showTimePicker(
      context: context,
      useRootNavigator: false,
      helpText: '취소 마감 시각 (한국 시간)',
      cancelText: '취소',
      confirmText: '선택',
      initialTime: TimeOfDay(hour: existing.hour, minute: existing.minute),
    );
    if (time == null || !mounted || widget.submitting) return;
    setState(
      () => _deadline = DateTime.utc(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ).subtract(_kst),
    );
  }

  Widget _field(
    String id,
    String label,
    Widget Function(FormFieldState<String> field) input, {
    bool required = false,
  }) => FormField<String>(
    key: ValueKey('ticketCreate_field_$id'),
    validator: (_) => _validate(id),
    builder: (field) => AppFormSection(
      title: label,
      required: required,
      children: [
        input(field),
        if (field.errorText case final message?)
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              key: ValueKey('ticketCreate_error_$id'),
              style: context.textStyles.caption1Regular.copyWith(
                color: context.colors.statusDestructive,
              ),
            ),
          ),
      ],
    ),
  );

  Widget _input(
    String id,
    String label, {
    bool required = false,
    String? hint,
    String? unit,
    TextInputType? keyboard,
    bool multiline = false,
  }) => _field(id, label, (field) {
    void changed(String value) {
      _text[id] = value;
      field.didChange(value);
    }

    final key = ValueKey('ticketCreate_$id');
    return Semantics(
      label: label,
      child: multiline
          ? AppTextArea(
              key: key,
              enabled: !widget.submitting,
              maxLength: 2000,
              onChanged: changed,
            )
          : AppTextField(
              key: key,
              enabled: !widget.submitting,
              invalid: field.hasError,
              hintText: hint,
              keyboardType: keyboard,
              textInputAction: TextInputAction.next,
              suffix: unit == null ? null : Text(unit),
              onChanged: changed,
            ),
    );
  }, required: required);

  @override
  Widget build(BuildContext context) {
    final enabled = !widget.submitting;
    return Form(
      key: _form,
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x5,
        children: [
          AppFormSection(
            title: '티켓 종류',
            required: true,
            children: [
              Wrap(
                spacing: AppSpacing.x2,
                children: [
                  for (final free in [false, true])
                    AppChip(
                      key: ValueKey(
                        free ? 'ticketCreate_free' : 'ticketCreate_paid',
                      ),
                      label: free ? '무료' : '유료',
                      selected: _free == free,
                      onTap: enabled
                          ? () => setState(() {
                              if (free) _text.remove('price');
                              _free = free;
                            })
                          : null,
                    ),
                ],
              ),
            ],
          ),
          if (!_free)
            _input(
              'price',
              '티켓 한 장 가격',
              required: true,
              unit: '원',
              keyboard: TextInputType.number,
            ),
          _input(
            'salesLimit',
            '판매 수량',
            required: true,
            unit: '장',
            keyboard: TextInputType.number,
          ),
          _input('bankName', '입금 은행', required: true),
          _input(
            'accountNumber',
            '계좌번호',
            required: true,
            hint: '숫자 또는 하이픈',
            keyboard: TextInputType.phone,
          ),
          _input('accountHolder', '예금주', required: true),
          _field(
            'cancelDeadline',
            '취소 마감',
            (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppDropdown(
                  key: const ValueKey('ticketCreate_cancelDeadline'),
                  value: _deadline == null
                      ? '공연 시작 시각'
                      : _deadlineLabel(_deadline!),
                  onTap: enabled
                      ? () async {
                          await _pickDeadline();
                          if (field.mounted) {
                            field.didChange(_deadline?.toIso8601String());
                          }
                        }
                      : null,
                ),
                if (_deadline != null)
                  TextButton(
                    onPressed: enabled
                        ? () {
                            setState(() => _deadline = null);
                            field.didChange(null);
                          }
                        : null,
                    child: const Text('공연 시작 시각으로 설정'),
                  ),
              ],
            ),
          ),
          AppFormSection(
            title: '문의 채널',
            required: true,
            children: [
              const Text('전화번호 또는 링크를 하나 이상 입력해 주세요.'),
              _input('contactPhone', '문의 전화번호', keyboard: TextInputType.phone),
              _input(
                'contactLink',
                '문의 링크',
                hint: 'https://',
                keyboard: TextInputType.url,
              ),
            ],
          ),
          _input('intro', '공연 소개', multiline: true),
          _input('notice', '관객 유의 사항', multiline: true),
          _field(
            'policy',
            '환불 규정과 티켓 안내',
            (field) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '관객은 설정한 취소 마감 시각까지 티켓을 취소할 수 있어요. 입금 계좌와 문의처도 확인해 주세요.',
                ),
                Row(
                  children: [
                    AppCheckbox(
                      key: const ValueKey('ticketCreate_policy'),
                      checked: _policy,
                      semanticLabel: '환불 규정과 티켓 안내 확인',
                      onChanged: enabled
                          ? (value) {
                              setState(() => _policy = value);
                              field.didChange(value.toString());
                            }
                          : null,
                    ),
                    const Flexible(child: Text('환불 규정과 티켓 안내를 확인했어요')),
                  ],
                ),
              ],
            ),
            required: true,
          ),
          AppButton(
            key: const ValueKey('ticketCreate_submit'),
            label: widget.submitLabel,
            loading: widget.submitting,
            onPressed: enabled ? _submit : null,
          ),
        ],
      ),
    );
  }
}

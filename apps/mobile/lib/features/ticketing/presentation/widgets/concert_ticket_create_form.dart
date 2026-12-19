import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_chip.dart';
import '../../../../shared/widgets/app_dropdown.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_time_sheet.dart';
import '../../../../shared/widgets/show/concert_date_sheet.dart';
import '../../../../shared/widgets/app_progress_bar.dart';
import '../../../../shared/widgets/app_selection_controls.dart';
import '../../../../shared/widgets/app_text_area.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../models/live_ticket_page.dart';
import '../../models/ticket_preview_concert.dart';
import 'contact_phone_input_formatter.dart';
import 'ticket_audience_preview.dart';
import 'ticket_concert_poster.dart';
import 'ticket_preview_scaffold.dart';

enum _TicketStep {
  pricing('가격과 계좌'),
  description('공연 소개 및 유의 사항'),
  contact('문의 채널과 환불 규정');

  const _TicketStep(this.title);
  final String title;
}

/// 계좌와 연락처 초안은 현재 폼의 수명 동안만 보관한다.
class ConcertTicketCreateForm extends StatefulWidget {
  const ConcertTicketCreateForm({
    super.key,
    required this.submitting,
    required this.onSubmit,
    this.concertStart,
    this.concertTitle,
    this.concertPlace,
    this.concert = const TicketPreviewConcert(),
    this.loadPreviewBands,
    this.submitLabel = '신청 링크 생성하기',
  });

  final bool submitting;
  final FutureOr<void> Function(LiveTicketPageDraft) onSubmit;
  final String? concertTitle;
  final String? concertPlace;
  final DateTime? concertStart;
  final String submitLabel;
  final TicketPreviewConcert concert;
  final Future<List<TicketPreviewBand>> Function()? loadPreviewBands;

  @override
  State<ConcertTicketCreateForm> createState() =>
      _ConcertTicketCreateFormState();
}

class _ConcertTicketCreateFormState extends State<ConcertTicketCreateForm> {
  static const _kst = Duration(hours: 9);
  final _form = GlobalKey<FormState>();
  final _controllers = <String, TextEditingController>{};
  final _heading = GlobalKey();
  _TicketStep _step = _TicketStep.pricing;
  MaterialPageRoute<void>? _previewRoute;
  bool _sending = false;
  bool get _busy => _sending || widget.submitting;
  bool _free = false;
  bool _policy = false;
  DateTime? _deadline;
  Future<List<TicketPreviewBand>>? _bands;

  @override
  void didUpdateWidget(ConcertTicketCreateForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadPreviewBands != widget.loadPreviewBands) _bands = null;
  }

  Future<List<TicketPreviewBand>> _requestBands() =>
      _bands = Future.sync(widget.loadPreviewBands!);

  @override
  void dispose() {
    // 계정이나 공연이 바뀌어 입력 폼이 사라지면 그 초안을 보여 주는 화면도 닫는다.
    final route = _previewRoute;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  String _value(String field) => _controllers[field]?.text.trim() ?? '';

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
        if (!_free && value.isNotEmpty && !_positiveInt(value)) {
          return '1원 이상의 가격을 입력해 주세요.';
        }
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
        if (value.isNotEmpty && !isValidContactPhone(value)) {
          return '전화번호의 숫자를 확인해 주세요.';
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

  void _showStep(_TicketStep step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _step != step) return;
      final heading = _heading.currentContext;
      if (heading != null) Scrollable.ensureVisible(heading);
    });
  }

  void _previous(_TicketStep from) {
    if (!mounted || _busy || _step != from || from == _TicketStep.pricing) {
      return;
    }
    _showStep(_TicketStep.values[from.index - 1]);
  }

  void _next(_TicketStep from) {
    if (!mounted || _busy || _step != from) return;
    final errors = _form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      Scrollable.ensureVisible(errors.first.context, alignment: 0.2);
      return;
    }
    if (from == _TicketStep.contact) {
      unawaited(_openPreview());
    } else {
      _showStep(_TicketStep.values[from.index + 1]);
    }
  }

  LiveTicketPageDraft _draft() => LiveTicketPageDraft(
    price: _free || _value('price').isEmpty ? null : int.parse(_value('price')),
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
  );

  Future<void> _openPreview() async {
    if (_previewRoute != null) return;
    FocusScope.of(context).unfocus();
    final draft = _draft();
    final preview = TicketPreviewScaffold(
      body: TicketAudiencePreview(
        draft: draft,
        concert: widget.concert,
        concertTitle: widget.concertTitle,
        concertPlace: widget.concertPlace,
        concertStart: widget.concertStart,
        initialBands: _bands,
        loadPreviewBands: widget.loadPreviewBands == null
            ? null
            : _requestBands,
      ),
      submitLabel: widget.submitLabel,
      onConfirm: () => _submit(draft),
    );
    final route = MaterialPageRoute<void>(builder: (_) => preview);
    _previewRoute = route;
    try {
      await Navigator.of(context, rootNavigator: true).push(route);
    } finally {
      _previewRoute = null;
    }
  }

  Future<void> _submit(LiveTicketPageDraft draft) async {
    if (!mounted || _busy || _previewRoute?.isCurrent != true) return;
    // 미리보기를 보는 사이에도 취소 마감 시각은 지날 수 있다.
    if (_validate('cancelDeadline') != null) {
      _showStep(_TicketStep.pricing);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _step == _TicketStep.pricing) {
          _form.currentState?.validate();
        }
      });
      return;
    }
    setState(() => _sending = true);
    try {
      await widget.onSubmit(draft);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  bool _picking = false;

  // 날짜와 시각은 서울의 달력 값으로 편집하고 저장할 때만 UTC 순간으로 환산한다.
  DateTime get _localDeadline =>
      (_deadline ?? widget.concertStart ?? DateTime.now()).toUtc().add(_kst);

  String _date(DateTime local) => local.toIso8601String().split('T').first;

  Future<void> _pickDeadline(
    FormFieldState<String> field, {
    required bool date,
  }) async {
    if (_picking || _busy || _step != _TicketStep.pricing) return;
    final now = DateTime.now().toUtc();
    final start = widget.concertStart;
    if (start != null && !start.isAfter(now)) return;
    final today = now.add(_kst);
    final current = _localDeadline;
    var day = current;
    var time = TimeOfDay.fromDateTime(current);
    _picking = true;
    FocusScope.of(context).unfocus();
    try {
      if (date) {
        final last = start?.toUtc().add(_kst);
        final first = DateTime(today.year, today.month, today.day);
        final picked = await showConcertDateSheet(
          context,
          initialDate: _date(current.isBefore(today) ? today : current),
          today: first,
          lastDate: last == null
              ? null
              : DateTime(last.year, last.month, last.day),
        );
        if (picked == null) return;
        day = DateTime.parse(picked);
      } else {
        final picked = await showAppTimeSheet(
          context,
          title: '취소 마감 시간 (한국 시간)',
          initialTime: time,
        );
        if (picked == null) return;
        time = picked;
      }
      if (!mounted ||
          !field.mounted ||
          _busy ||
          _step != _TicketStep.pricing ||
          widget.concertStart != start) {
        return;
      }
      final next = DateTime.utc(
        day.year,
        day.month,
        day.day,
        time.hour,
        time.minute,
      ).subtract(_kst);
      setState(() => _deadline = next);
      field.didChange(next.toIso8601String());
    } finally {
      _picking = false;
    }
  }

  Widget _deadlineFields(FormFieldState<String> field) {
    final local = _localDeadline;
    final showValue = _deadline != null || widget.concertStart != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final date = Semantics(
              label: '취소 마감 날짜',
              child: AppDropdown(
                key: const ValueKey('ticketCreate_cancelDeadline'),
                filled: true,
                invalid: field.hasError,
                hintText: '날짜',
                icon: AppIcons.calendar,
                value: showValue ? concertDateLabel(_date(local)) : null,
                onTap: _busy ? null : () => _pickDeadline(field, date: true),
              ),
            );
            final time = Semantics(
              label: '취소 마감 시간',
              child: AppDropdown(
                key: const ValueKey('ticketCreate_cancelTime'),
                filled: true,
                invalid: field.hasError,
                hintText: '시간',
                value: showValue
                    ? appTimeLabel(TimeOfDay.fromDateTime(local))
                    : null,
                onTap: _busy ? null : () => _pickDeadline(field, date: false),
              ),
            );
            if (constraints.maxWidth < 310 ||
                MediaQuery.textScalerOf(context).scale(AppFontSize.body1) >
                    AppFontSize.body1 * 1.15) {
              return Column(spacing: AppSpacing.x2, children: [date, time]);
            }
            return Row(
              spacing: AppSpacing.x3,
              children: [
                Expanded(flex: 53, child: date),
                Expanded(flex: 47, child: time),
              ],
            );
          },
        ),
        Text(
          '기본값은 공연 시작 시간이에요. 공연 시작 이후는 선택할 수 없어요. 신청 페이지를 만든 뒤에는 바꿀 수 없어요.',
          style: context.textStyles.caption1Regular.copyWith(
            color: context.colors.labelAlternative,
          ),
        ),
        if (_deadline != null)
          TextButton(
            key: const ValueKey('ticketCreate_resetDeadline'),
            onPressed: _busy
                ? null
                : () {
                    setState(() => _deadline = null);
                    field.didChange(null);
                  },
            child: const Text('공연 시작 시간으로 설정'),
          ),
      ],
    );
  }

  Widget _field(
    String id,
    String label,
    Widget Function(FormFieldState<String> field) input, {
    bool required = false,
    bool inline = false,
  }) => FormField<String>(
    key: ValueKey('ticketCreate_field_$id'),
    validator: (_) => _validate(id),
    builder: (field) {
      final children = [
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
      ];
      if (inline) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.x1,
          children: children,
        );
      }
      return AppFormSection(
        title: label,
        required: required,
        children: children,
      );
    },
  );

  Widget _input(
    String id,
    String label, {
    bool required = false,
    String? hint,
    String? unit,
    TextInputType? keyboard,
    List<TextInputFormatter>? inputFormatters,
    bool multiline = false,
    bool inline = false,
  }) => _field(
    id,
    label,
    (field) {
      final controller = _controllers.putIfAbsent(
        id,
        TextEditingController.new,
      );
      final key = ValueKey('ticketCreate_$id');
      return Semantics(
        label: label,
        child: multiline
            ? AppTextArea(
                key: key,
                controller: controller,
                enabled: !_busy,
                maxLength: 2000,
                onChanged: field.didChange,
              )
            : AppTextField(
                key: key,
                controller: controller,
                enabled: !_busy,
                invalid: field.hasError,
                hintText: hint,
                keyboardType: keyboard,
                inputFormatters: inputFormatters,
                textInputAction: TextInputAction.next,
                suffix: unit == null ? null : Text(unit),
                onChanged: field.didChange,
              ),
      );
    },
    required: required,
    inline: inline,
  );

  List<Widget> _concertInfo() {
    final concert = widget.concert;
    final bands = widget.loadPreviewBands == null
        ? null
        : _bands ?? _requestBands();
    final styles = context.textStyles;
    final colors = context.colors;
    final start = widget.concertStart?.toUtc().add(_kst);
    final end = concert.endTime;
    Widget info(String name, String value) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.x2,
      children: [
        SizedBox(
          width: 36,
          child: Text(
            name,
            style: styles.caption1Regular.copyWith(
              color: colors.labelAlternative,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: styles.caption1Regular.copyWith(color: colors.labelNormal),
          ),
        ),
      ],
    );
    final details = [
      if (widget.concertTitle case final title?) info('공연명', title),
      if (start != null) ...[
        info('날짜', concertDateLabel(_date(start))),
        info(
          '시간',
          [
            appTimeLabel(TimeOfDay.fromDateTime(start)),
            if (end != null && end.length >= 5) end.substring(0, 5),
          ].join(' ~ '),
        ),
      ],
      if (widget.concertPlace case final place?) info('장소', place),
      if (concert.genres.isNotEmpty) info('장르', concert.genres.join(', ')),
      if (bands != null)
        FutureBuilder<List<TicketPreviewBand>>(
          future: bands,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return info('출연', '불러오는 중이에요.');
            }
            if (snapshot.hasError) {
              return AppButton(
                key: const ValueKey('ticketCreate_retryBands'),
                label: '출연 팀 다시 불러오기',
                variant: AppButtonVariant.weak,
                onPressed: _busy
                    ? null
                    : () {
                        if (identical(bands, _bands)) {
                          setState(() => _bands = null);
                        }
                      },
              );
            }
            final names = snapshot.requireData.map((band) => band.name);
            return info(
              '출연',
              names.isEmpty ? '등록된 출연 팀이 없어요.' : names.join(', '),
            );
          },
        ),
    ];
    return [
      if (details.isNotEmpty)
        AppFormSection(
          title: '공연 기본 정보',
          children: [
            Container(
              padding: const EdgeInsets.all(AppSpacing.x3_5),
              decoration: BoxDecoration(
                color: colors.fillStrong,
                borderRadius: BorderRadius.circular(AppRadius.xl),
              ),
              child: Row(
                spacing: AppSpacing.x3,
                children: [
                  SizedBox(
                    width: 62,
                    height: 86,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: TicketConcertPoster(
                        url: concert.posterImageUrl,
                        compact: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: AppSpacing.x1,
                      children: details,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
    ];
  }

  List<Widget> _pricingFields(bool enabled) => [
    Column(
      spacing: AppSpacing.x2,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: AppSpacing.x2,
          children: [
            Expanded(
              child: Text(
                '티켓 가격 (1장)',
                style: context.textStyles.title2SemiBold,
              ),
            ),
            AppChip(
              key: const ValueKey('ticketCreate_free'),
              label: '무료',
              selected: _free,
              onTap: enabled
                  ? () => setState(() {
                      _free = !_free;
                      if (_free) _controllers['price']?.clear();
                    })
                  : null,
            ),
          ],
        ),
        if (!_free)
          _input(
            'price',
            '티켓 한 장 가격',
            inline: true,
            hint: '비워 두면 무료 공연이 돼요',
            unit: '원',
            keyboard: TextInputType.number,
          )
        else
          Text(
            '관객 페이지에 무료로 표시되고 입금 안내 없이 바로 신청돼요.',
            style: context.textStyles.caption1Regular.copyWith(
              color: context.colors.accentText,
            ),
          ),
      ],
    ),
    AppFormSection(
      title: '입금 계좌',
      required: true,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.x3,
          children: [
            Expanded(
              child: _input('bankName', '입금 은행', inline: true, hint: '은행'),
            ),
            Expanded(
              child: _input(
                'accountNumber',
                '계좌번호',
                inline: true,
                hint: '계좌번호',
                keyboard: TextInputType.phone,
              ),
            ),
          ],
        ),
        _input('accountHolder', '예금주', inline: true, hint: '예금주'),
      ],
    ),
    _input(
      'salesLimit',
      '판매 수량 한도',
      required: true,
      unit: '장',
      keyboard: TextInputType.number,
    ),
    _field('cancelDeadline', '취소 마감 일시', _deadlineFields),
  ];

  List<Widget> _contactFields(bool enabled) => [
    AppFormSection(
      title: '문의 채널',
      required: true,
      children: [
        const Text('전화번호 또는 링크를 하나 이상 입력해 주세요.'),
        _input(
          'contactPhone',
          '전화번호',
          hint: '숫자만 입력해 주세요.',
          keyboard: TextInputType.number,
          inputFormatters: const [ContactPhoneInputFormatter()],
        ),
        _input(
          'contactLink',
          '링크',
          hint: '관객이 문의할 수 있는 링크를 첨부해 주세요.',
          keyboard: TextInputType.url,
        ),
      ],
    ),
    _field(
      'policy',
      '환불 규정과 티켓 안내',
      (field) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('관객은 설정한 취소 마감 시각까지 티켓을 취소할 수 있어요. 입금 계좌와 문의처도 확인해 주세요.'),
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
  ];

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final enabled = !_busy;
    return Form(
      key: _form,
      canPop: step == _TicketStep.pricing && enabled,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _previous(step);
      },
      autovalidateMode: AutovalidateMode.onUserInteractionIfError,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: AppSpacing.x5,
        children: [
          Semantics(
            key: _heading,
            header: true,
            child: AppStepProgress(
              current: step.index + 1,
              total: _TicketStep.values.length,
              title: step.title,
              trailingLabel: '${step.index + 1} / 3',
              compact: true,
            ),
          ),
          if (step == _TicketStep.pricing) ..._concertInfo(),
          ...switch (step) {
            _TicketStep.pricing => _pricingFields(enabled),
            _TicketStep.description => [
              _input('intro', '공연 소개', multiline: true),
              _input('notice', '관객 유의 사항', multiline: true),
            ],
            _TicketStep.contact => _contactFields(enabled),
          },
          if (step != _TicketStep.pricing)
            AppButton(
              key: const ValueKey('ticketCreate_previous'),
              label: '이전',
              variant: AppButtonVariant.weak,
              onPressed: enabled ? () => _previous(step) : null,
            ),
          AppButton(
            key: const ValueKey('ticketCreate_next'),
            label: step == _TicketStep.contact ? '관객용 티켓 미리보기' : '다음',
            onPressed: enabled ? () => _next(step) : null,
          ),
        ],
      ),
    );
  }
}

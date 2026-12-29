import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/qr/qr_detail_row.dart';
import '../../models/live_entry.dart';
import '../view_models/live_entry_view_model.dart';
import 'live_entry_guest_details.dart';

/// Figma 2217:123579, 123675, 123724. 명단에서 신청을 고르고 입장은 확인 시트에 맡긴다.
class LiveEntryGuestSearch extends StatefulWidget {
  const LiveEntryGuestSearch({
    super.key,
    required this.state,
    required this.vm,
    required this.busy,
    required this.onBack,
    required this.onSelect,
  });

  final LiveEntryState state;
  final LiveEntryViewModel vm;
  final bool busy;
  final VoidCallback onBack;
  final ValueChanged<LiveEntryGuest> onSelect;

  @override
  State<LiveEntryGuestSearch> createState() => _LiveEntryGuestSearchState();
}

class _LiveEntryGuestSearchState extends State<LiveEntryGuestSearch> {
  late final _controller = TextEditingController(text: widget.state.query);
  final _focus = FocusNode();
  Timer? _debounce;
  late String _query = widget.state.query;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !widget.busy) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _change(String value) {
    final query = value.trim();
    if (_query == query) return;
    _debounce?.cancel();
    setState(() => _query = query);
    if (query.isEmpty) {
      // 입력을 지우면 진행 중인 명단 조회도 즉시 무효화한다.
      widget.vm.search('');
    } else {
      _debounce = Timer(const Duration(milliseconds: 300), _search);
    }
  }

  void _search() {
    _debounce?.cancel();
    if (widget.busy || _query.isEmpty) return;
    if (_query == widget.state.query && !widget.state.results.hasError) return;
    widget.vm.search(_query);
  }

  void _select(LiveEntryGuest guest) {
    if (!mounted ||
        widget.busy ||
        _query != widget.state.query ||
        widget.state.results.asData?.value.contains(guest) != true) {
      return;
    }
    _focus.unfocus();
    widget.onSelect(guest);
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    // 검색을 기다리는 동안에도 이전 검색어의 관객을 선택할 수 없게 한다.
    final matches = _query.isNotEmpty && _query == state.query;
    final guests = matches ? state.results.asData?.value : null;
    return Scaffold(
      appBar: AppTopBar(
        title: '이름으로 찾기',
        leading: AppIconButton(
          key: const ValueKey('live_entry_search_back'),
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '스캔으로 돌아가기',
          onPressed: () {
            _debounce?.cancel();
            _focus.unfocus();
            widget.onBack();
          },
        ),
      ),
      body: SafeArea(
        top: false,
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x5,
                  AppSpacing.x4,
                  AppSpacing.x5,
                  0,
                ),
                child: AppFormSection(
                  title: '이름',
                  children: [
                    AppTextField(
                      key: const ValueKey('live_entry_search_field'),
                      controller: _controller,
                      focusNode: _focus,
                      hintText: '이름을 입력해 주세요.',
                      prefix: AppIcon(
                        AppIcons.search,
                        color: context.colors.labelAlternative,
                      ),
                      enabled: !widget.busy,
                      textInputAction: TextInputAction.search,
                      onChanged: _change,
                      onSubmitted: (_) {
                        _focus.unfocus();
                        _search();
                      },
                    ),
                  ],
                ),
              ),
            ),
            if (guests != null && guests.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.x5,
                    AppSpacing.x7_5 * 2,
                    AppSpacing.x5,
                    AppSpacing.x1_5,
                  ),
                  child: Text(
                    '검색 결과 ${guests.length}',
                    style: context.textStyles.caption1Medium.copyWith(
                      color: context.colors.labelNormal,
                    ),
                  ),
                ),
              ),
              SliverList.builder(
                itemCount: guests.length,
                itemBuilder: (context, index) {
                  final guest = guests[index];
                  return QrDetailRow(
                    key: ValueKey('live_entry_guest_${guest.bookingId}'),
                    name: guest.name,
                    phone: '***-****-${guest.phoneLast4}',
                    detail: [
                      '${guest.quantity}매',
                      ?guest.invitedBandName,
                    ].join(' | '),
                    badge: LiveEntryGuestBadge(guest: guest),
                    onTap: widget.busy ? null : () => _select(guest),
                  );
                },
              ),
            ] else
              SliverFillRemaining(
                hasScrollBody: false,
                child: _query.isEmpty || guests != null
                    ? _SearchHint(noMatches: guests != null)
                    : matches && state.results.hasError
                    ? ErrorView(
                        message: '관객 명단을 불러오지 못했어요.',
                        actionLabel: '다시 검색',
                        onAction: _search,
                      )
                    : const LoadingView(),
              ),
          ],
        ),
      ),
    );
  }
}

class _SearchHint extends StatelessWidget {
  const _SearchHint({required this.noMatches});

  final bool noMatches;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = context.textStyles;
    return Align(
      alignment: Alignment(0, noMatches ? -0.32 : -0.16),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.x5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.search,
              size: AppSpacing.x7_5 * 2,
              color: colors.inverseBackground,
            ),
            const SizedBox(height: AppSpacing.x3),
            if (noMatches) ...[
              Text(
                '일치하는 티켓이 없어요',
                style: text.title2SemiBold.copyWith(color: colors.labelNormal),
              ),
              const SizedBox(height: AppSpacing.x2),
            ],
            Text(
              noMatches
                  ? '입금자 이름이 다를 수 있어요'
                  : '관객이 예매할 때 쓴 이름과\n휴대폰 뒷 4자리로 찾아보세요.',
              textAlign: TextAlign.center,
              style: text.body1Regular.copyWith(color: colors.labelAssistive),
            ),
          ],
        ),
      ),
    );
  }
}

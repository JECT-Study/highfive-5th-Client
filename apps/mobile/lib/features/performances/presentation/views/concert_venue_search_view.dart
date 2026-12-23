import 'package:flutter/material.dart';

import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_theme.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_form_section.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_text_field.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../../shared/widgets/show/location_list_item.dart';
import '../../models/concert_venue.dart';
import '../view_models/concert_venue_search_view_model.dart';
import '../widgets/kakao_venue_search_host.dart';

/// Figma 합동공연생성-장소검색 (2217:123484).
class ConcertVenueSearchView extends StatelessWidget {
  const ConcertVenueSearchView({
    super.key,
    required this.javascriptAppKey,
    required this.onConfirmVenue,
    this.search,
  });

  final String javascriptAppKey;
  final Future<ConcertVenue?> Function(ConcertVenue) onConfirmVenue;
  final VenueSearch? search;

  @override
  Widget build(BuildContext context) {
    final supplied = search;
    if (supplied != null) {
      return _SearchForm(search: supplied, onConfirmVenue: onConfirmVenue);
    }
    return KakaoVenueSearchHost(
      javascriptAppKey: javascriptAppKey,
      builder: (context, search) =>
          _SearchForm(search: search, onConfirmVenue: onConfirmVenue),
    );
  }
}

class _SearchForm extends StatefulWidget {
  const _SearchForm({required this.search, required this.onConfirmVenue});

  final VenueSearch search;
  final Future<ConcertVenue?> Function(ConcertVenue) onConfirmVenue;

  @override
  State<_SearchForm> createState() => _SearchFormState();
}

class _SearchFormState extends State<_SearchForm> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _confirming = false;
  late final _model = ConcertVenueSearchViewModel(
    (query, page) => widget.search(query, page),
  );

  void _change(String input) {
    if (_model.query != input.trim() && _scroll.hasClients) _scroll.jumpTo(0);
    _model.changeQuery(input);
  }

  void _searchAgain() {
    _focus.requestFocus();
    _controller.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _controller.text.length,
    );
  }

  Future<void> _confirm(ConcertVenue venue) async {
    if (_confirming) return;
    _confirming = true;
    _focus.unfocus();
    try {
      final confirmed = await widget.onConfirmVenue(venue);
      if (confirmed != null &&
          mounted &&
          ModalRoute.isCurrentOf(context) == true) {
        Navigator.pop(context, confirmed);
      }
    } finally {
      _confirming = false;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    _scroll.dispose();
    _model.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppTopBar(
        title: '공연 장소 검색',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.arrowBack),
          tooltip: '뒤로 가기',
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.x5,
                AppSpacing.x4,
                AppSpacing.x5,
                AppSpacing.x4,
              ),
              child: AppFormSection(
                title: '이름',
                children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _controller,
                    builder: (context, input, _) => AppTextField(
                      key: const ValueKey('venueSearch_field'),
                      controller: _controller,
                      focusNode: _focus,
                      variant: AppTextFieldVariant.search,
                      radius: AppRadius.full,
                      hintText: '공연장 이름을 입력해 주세요',
                      textInputAction: TextInputAction.search,
                      prefix: AppIcon(
                        AppIcons.search,
                        color: context.colors.labelAlternative,
                      ),
                      suffix: input.text.isEmpty
                          ? null
                          : AppIconButton(
                              icon: AppIcon(
                                AppIcons.deleteFill,
                                size: AppSpacing.x5,
                                color: context.colors.labelDisable,
                              ),
                              tooltip: '검색어 지우기',
                              onPressed: () {
                                _controller.clear();
                                _change('');
                                _focus.requestFocus();
                              },
                            ),
                      onChanged: _change,
                      onSubmitted: (value) {
                        _model.submit(value);
                        _focus.unfocus();
                      },
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListenableBuilder(
                listenable: _model,
                builder: (context, _) => _results(context),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _results(BuildContext context) {
    final status = _model.status;
    if (status == VenueSearchStatus.idle) return const SizedBox.shrink();
    if (_model.items.isEmpty && status == VenueSearchStatus.loading) {
      return const LoadingView();
    }
    if (status == VenueSearchStatus.waiting) return const SizedBox.shrink();
    final failed = status == VenueSearchStatus.failure;
    return ListView(
      controller: _scroll,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        if (!failed || _model.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: Text(
              '검색 결과 ${_model.totalCount}',
              style: context.textStyles.caption1Medium.copyWith(
                color: context.colors.labelNeutral,
              ),
            ),
          ),
        for (final venue in _model.items)
          LocationListItem(
            name: venue.name,
            address: venue.address,
            iconColor: context.colors.accentStrong,
            onTap: () => _confirm(venue),
          ),
        if (failed)
          ErrorView(
            message: '장소 검색 결과를 불러오지 못했어요.',
            actionLabel: '다시 시도',
            actionKey: const ValueKey('venueSearch_retry'),
            onAction: _model.load,
          )
        else if (_model.hasNext)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
            child: AppButton(
              key: const ValueKey('venueSearch_more'),
              label: '결과 더 보기',
              variant: AppButtonVariant.weak,
              loading: status == VenueSearchStatus.loading,
              onPressed: _model.load,
            ),
          ),
        if (!failed)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.x5),
            child: Column(
              children: [
                Text(
                  '찾는 장소가 없나요?',
                  style: context.textStyles.body1Regular.copyWith(
                    color: context.colors.labelAssistive,
                  ),
                ),
                TextButton(
                  onPressed: _searchAgain,
                  style: TextButton.styleFrom(
                    foregroundColor: context.colors.labelNormal,
                    textStyle: context.textStyles.body1SemiBold,
                  ).copyWith(overlayColor: noPressOverlay),
                  child: const Text('다른 이름으로 검색하기'),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/performances/models/concert_venue.dart';
import '../features/performances/models/host_band.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../features/performances/presentation/views/concert_creation_view.dart';
import '../features/performances/presentation/widgets/host_band_picker_sheet.dart';
import '../shared/widgets/app_icon.dart';
import '../shared/widgets/app_top_bar.dart';
import '../shared/widgets/error_view.dart';
import '../shared/widgets/loading_view.dart';

/// `/shows/new`의 공용 진입점. 대표 밴드가 여럿일 때만 사용자가 주최 팀을 고른다.
class ConcertCreationEntry extends ConsumerStatefulWidget {
  const ConcertCreationEntry({
    super.key,
    this.hostBand,
    required this.onClose,
    required this.onCreated,
    required this.onSearchVenue,
  });

  final HostBand? hostBand;
  final VoidCallback onClose;
  final ValueChanged<int> onCreated;
  final Future<ConcertVenue?> Function() onSearchVenue;

  @override
  ConsumerState<ConcertCreationEntry> createState() =>
      _ConcertCreationEntryState();
}

class _ConcertCreationEntryState extends ConsumerState<ConcertCreationEntry> {
  Object? _session;
  HostBand? _picked;
  bool _picking = false;

  Future<void> _pickBand() async {
    if (!mounted || _picking || ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final bands = ref.read(hostBandsProvider);
    if (bands.isLoading || (bands.asData?.value.length ?? 0) < 2) return;
    final session = _session;
    _picking = true;
    final band = await showHostBandPickerSheet(context);
    if (!mounted) return;
    final current = ModalRoute.of(context)?.isCurrent == true;
    final latest = ref.read(hostBandsProvider);
    setState(() {
      _picking = false;
      if (current &&
          identical(session, ref.read(concertCreationSessionProvider)) &&
          !latest.isLoading &&
          latest.asData?.value.contains(band) == true) {
        _picked = band;
      }
    });
    if (band == null && current) {
      widget.onClose();
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget form(HostBand band) => ConcertCreationView(
      key: ObjectKey(band),
      hostBand: band,
      onClose: widget.onClose,
      onCreated: widget.onCreated,
      onSearchVenue: widget.onSearchVenue,
    );

    if (widget.hostBand case final band?) return form(band);
    final session = ref.watch(concertCreationSessionProvider);
    if (!identical(_session, session)) {
      _session = session;
      _picked = null;
    }
    // 폼은 같은 세션의 초안을 유지한다. 작성 후 대표 권한은 생성 요청 직전에 다시 조회한다.
    if (_picked case final band?) return form(band);
    final bands = ref.watch(hostBandsProvider);
    if (_picking) return const SizedBox.expand();
    final options = bands.asData?.value;
    if (!bands.isLoading && options != null && options.isNotEmpty) {
      if (options.singleOrNull case final band?) {
        _picked = band;
        return form(band);
      }
      if (ModalRoute.isCurrentOf(context) == true) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _pickBand());
      }
      return const SizedBox.expand();
    }

    return Scaffold(
      appBar: AppTopBar(
        title: '합동 공연 만들기',
        leading: AppIconButton(
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: widget.onClose,
        ),
      ),
      body: SafeArea(
        top: false,
        child: bands.when(
          skipLoadingOnRefresh: false,
          loading: () => const LoadingView(),
          error: (_, _) => ErrorView(
            message: '밴드 목록을 불러오지 못했어요.',
            actionLabel: '다시 시도',
            onAction: () => ref.invalidate(hostBandsProvider),
          ),
          data: (_) => ErrorView(
            message: '공연을 만들 수 있는 대표 밴드가 없어요.',
            actionLabel: '닫기',
            onAction: widget.onClose,
          ),
        ),
      ),
    );
  }
}

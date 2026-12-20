import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/auth/models/session.dart';
import '../features/auth/presentation/view_models/session_view_model.dart';
import '../features/bands/data/repositories/band_profile_repository.dart';
import '../features/bands/models/band_profile.dart';
import '../features/bands/presentation/providers/band_profile_providers.dart';
import '../features/bands/presentation/widgets/band_invite_share.dart';
import '../shared/theme/app_colors.dart';
import '../shared/theme/app_radius.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/widgets/home/home_team_profile.dart';

/// 화면에 들어온 팀만 읽는다. 계정이 바뀌면 같은 팀도 이전 코드를 재사용하지 않는다.
final _invite = FutureProvider.autoDispose
    .family<BandInvite?, ({Session owner, int id})>((ref, key) async {
      final repository = ref.watch(bandProfileRepositoryProvider);
      final bands = await ref.watch(myBandsProvider.future);
      if (!ref.mounted ||
          ref.read(sessionProvider).asData?.value != key.owner ||
          !bands.any((band) => band.bandId == key.id)) {
        return null;
      }
      return repository.fetchInvite(key.id);
    }, retry: (_, _) => null);

/// 홈의 내 밴드 초대 카드. 여러 팀이면 가입 순서대로 옆으로 넘겨 본다.
class LiveHomeBandSection extends ConsumerStatefulWidget {
  const LiveHomeBandSection({super.key, required this.isActive});

  final bool isActive;

  @override
  ConsumerState<LiveHomeBandSection> createState() =>
      _LiveHomeBandSectionState();
}

class _LiveHomeBandSectionState extends ConsumerState<LiveHomeBandSection> {
  late final AppLifecycleListener _lifecycle;
  final _unavailable = <int>{};
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _refresh);
  }

  @override
  void didUpdateWidget(LiveHomeBandSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_started && !oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
    }
  }

  void _refresh() {
    if (mounted &&
        widget.isActive &&
        _started &&
        ref.read(sessionProvider).asData?.value != null &&
        !ref.read(myBandsProvider).isLoading) {
      ref.invalidate(myBandsProvider);
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.isActive && !_started) return const SizedBox.shrink();
    final session = ref.watch(sessionProvider);
    final owner = session.asData?.value;
    if (owner == null || session.isLoading) return const SizedBox.shrink();
    _started = true;
    ref.listen(myBandsProvider, (_, next) {
      if (!next.isLoading) _unavailable.clear();
    });
    final bands = ref.watch(myBandsProvider);
    if (bands.hasError) return const SizedBox.shrink();
    final items = <int, MyBand>{
      for (final band in bands.value ?? const <MyBand>[])
        if (!_unavailable.contains(band.bandId)) band.bandId: band,
    }.values.toList();
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.x5 + AppSpacing.x2),
      child: SizedBox(
        height: HomeTeamProfile.height,
        child: PageView.builder(
          key: ObjectKey(owner),
          itemCount: items.length,
          itemBuilder: (_, index) {
            final band = items[index];
            return Padding(
              key: ValueKey(band.bandId),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.x5),
              child: Consumer(
                builder: (context, cardRef, _) =>
                    _card(context, cardRef, owner, band, bands.isLoading),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _card(
    BuildContext context,
    WidgetRef cardRef,
    Session owner,
    MyBand band,
    bool refreshing,
  ) {
    final id = band.bandId;
    final provider = _invite((owner: owner, id: id));
    final result = cardRef.watch(provider);
    final invite = result.value;
    if (result.hasError || invite == null) {
      if (!result.isLoading && !refreshing) {
        // 조회 불가·코드 없는 팀은 페이지에서 빼고 다음 팀을 같은 자리에 표시한다.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!context.mounted || !identical(cardRef.read(provider), result)) {
            return;
          }
          setState(() => _unavailable.add(id));
        });
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.raisedSurface,
          borderRadius: BorderRadius.circular(AppRadius.md),
        ),
      );
    }
    void share() {
      if (!context.mounted || !widget.isActive) return;
      final session = cardRef.read(sessionProvider);
      if (session.isLoading || session.asData?.value != owner) return;
      final membership = cardRef.read(myBandsProvider);
      if (membership.isLoading ||
          membership.asData?.value.any((b) => b.bandId == id) != true) {
        return;
      }
      final current = cardRef.read(provider);
      if (current.isLoading || current.asData?.value != invite) return;
      shareBandInvite(context, cardRef, name: band.name, code: invite.code);
    }

    return HomeTeamProfile(
      name: band.name,
      memberLabel: '팀원 ${invite.memberCount}',
      image: switch (band.profileImageUrl) {
        final url? when url.trim().isNotEmpty => NetworkImage(url),
        _ => null,
      },
      codeLabel: '초대코드',
      code: invite.code,
      shareLabel: '공유',
      onSharePressed: widget.isActive && !refreshing && !result.isLoading
          ? share
          : null,
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/bands/presentation/providers/band_profile_providers.dart';
import '../features/chat/data/repositories/band_inquiry_repository.dart';
import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../features/chat/presentation/view_models/chat_command_view_model.dart';
import '../features/chat/presentation/widgets/chat_status.dart';
import '../shared/theme/app_spacing.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/app_button.dart';
import '../shared/widgets/app_list_row.dart';
import '../shared/widgets/app_selection_controls.dart';
import '../shared/widgets/loading_view.dart';
import 'chat_composition.dart';

/// 한 화면의 밴드 행들이 같은 세션의 소속 목록을 공유한다. MEMBER도 자신의 밴드다.
final inquiryMembershipsProvider =
    AsyncNotifierProvider.autoDispose<
      InquiryMemberships,
      List<InquiryBandMembership>
    >(InquiryMemberships.new, retry: (_, _) => null);

class InquiryMemberships extends AsyncNotifier<List<InquiryBandMembership>> {
  @override
  FutureOr<List<InquiryBandMembership>> build() {
    ref.watch(bandMembersRevisionProvider);
    return switch (ref.watch(chatRemoteRepositoryProvider)) {
      BandInquiryRepository bands => bands.fetchInquiryBands(),
      _ => const [],
    };
  }

  void updateFromSelection(BandInquirySelectionRequired selection) {
    state = AsyncData(selection.memberships);
  }
}

class BandProfileInquiryButton extends ConsumerStatefulWidget {
  const BandProfileInquiryButton({
    super.key,
    required this.targetBandId,
    required this.onOpenRoom,
    this.showRetry = true,
  });

  final int targetBandId;
  final ValueChanged<String> onOpenRoom;
  final bool showRetry;

  @override
  ConsumerState<BandProfileInquiryButton> createState() =>
      _BandProfileInquiryButtonState();
}

class _BandProfileInquiryButtonState
    extends ConsumerState<BandProfileInquiryButton> {
  var _picking = false;
  var _retryLookup = false;

  @override
  Widget build(BuildContext context) {
    if (widget.targetBandId <= 0) return const SizedBox.shrink();
    final memberships = ref.watch(inquiryMembershipsProvider);
    if (memberships.hasError && (widget.showRetry || _retryLookup)) {
      return AppButton(
        label: '문의 권한 다시 확인',
        variant: AppButtonVariant.weak,
        onPressed: () => ref.invalidate(inquiryMembershipsProvider),
      );
    }
    final bands = memberships.asData?.value;
    if (bands == null || !_canInquire(bands, widget.targetBandId)) {
      return const SizedBox.shrink();
    }
    final repository = ref.watch(chatRemoteRepositoryProvider);
    if (repository == null || repository is! BandInquiryRepository) {
      return const SizedBox.shrink();
    }
    return ProviderScope(
      key: ValueKey((repository, widget.targetBandId)),
      overrides: [chatRepositoryProvider.overrideWithValue(repository)],
      child: Consumer(
        builder: (context, commandRef, _) {
          final command = commandRef.watch(chatCommandProvider);
          final button = AppButton(
            key: const ValueKey('bandInquiry_open'),
            label: '밴드에 문의하기',
            loading: command.isLoading || (_picking && memberships.isLoading),
            onPressed: () => _open(commandRef, repository),
          );
          if (command.error case final error?
              when error is! BandInquirySelectionRequired) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ChatStatus(error: error),
                button,
              ],
            );
          }
          return button;
        },
      ),
    );
  }

  Future<void> _open(WidgetRef commandRef, ChatRepository repository) async {
    if (_picking) return;
    final target = widget.targetBandId;
    final page = ModalRoute.of(context);
    final tabVisibility = TickerMode.getValuesNotifier(context);

    bool isSamePage() =>
        mounted &&
        widget.targetBandId == target &&
        page?.isActive != false &&
        identical(repository, ref.read(chatRemoteRepositoryProvider));
    bool isSameTarget() =>
        isSamePage() &&
        _canInquire(
          ref.read(inquiryMembershipsProvider).asData?.value ?? const [],
          target,
        );
    bool visible() => page?.isCurrent != false && tabVisibility.value.enabled;

    _picking = true;
    try {
      // 목록을 본 뒤 대표자가 바뀌거나 상대 밴드에 합류했을 수 있다.
      // 전송 권한은 저장소와 서버도 각각 확인한다.
      final List<InquiryBandMembership> memberships;
      try {
        memberships = await ref.refresh(inquiryMembershipsProvider.future);
      } catch (_) {
        // 팀 목록에서는 문의를 누른 행에만 재조회 버튼을 보인다.
        if (isSamePage()) setState(() => _retryLookup = true);
        return;
      }
      if (!isSamePage() || !visible()) return;
      if (!_canInquire(memberships, target)) {
        final reason = memberships.any((band) => band.bandId == target)
            ? ChatFailure.ownBand
            : ChatFailure.forbidden;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: ChatStatus(error: ChatException(reason))),
        );
        return;
      }
      if (!mounted || !commandRef.context.mounted) return;
      final leaders = memberships.where((band) => band.isLeader);
      String? id;
      var needsSelection = leaders.length > 1;
      if (!needsSelection) {
        id = await commandRef
            .read(chatCommandProvider.notifier)
            .createBandInquiry(
              targetBandId: target,
              bandId: leaders.single.bandId,
              requireSingleLeader: true,
              canSubmit: () => isSameTarget() && visible(),
            );
        if (!isSamePage() || !commandRef.context.mounted) return;
        if (commandRef.read(chatCommandProvider).error
            case final BandInquirySelectionRequired selection) {
          ref
              .read(inquiryMembershipsProvider.notifier)
              .updateFromSelection(selection);
          needsSelection = true;
        } else if (commandRef.read(chatCommandProvider).error
            case ChatException(
              reason: ChatFailure.ownBand || ChatFailure.forbidden,
            )) {
          ref.invalidate(inquiryMembershipsProvider);
        }
      }
      if (needsSelection && mounted && visible()) {
        id = await showAppBottomSheet<String>(
          context,
          scrollable: true,
          builder: (_) => ProviderScope(
            overrides: [chatRepositoryProvider.overrideWithValue(repository)],
            child: _SenderSheet(
              target: target,
              session: repository,
              isSameTarget: isSameTarget,
            ),
          ),
        );
      }
      if (id != null && isSameTarget() && visible()) widget.onOpenRoom(id);
    } finally {
      _picking = false;
    }
  }
}

bool _canInquire(List<InquiryBandMembership> bands, int target) =>
    !bands.any((band) => band.bandId == target) &&
    bands.any((band) => band.isLeader);

class _SenderSheet extends ConsumerStatefulWidget {
  const _SenderSheet({
    required this.target,
    required this.session,
    required this.isSameTarget,
  });
  final int target;
  final ChatRepository session;
  final bool Function() isSameTarget;

  @override
  ConsumerState<_SenderSheet> createState() => _SenderSheetState();
}

class _SenderSheetState extends ConsumerState<_SenderSheet> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    if (!identical(widget.session, ref.watch(chatRemoteRepositoryProvider))) {
      return const ChatStatus(error: ChatException(ChatFailure.sessionEnded));
    }
    final memberships = ref.watch(inquiryMembershipsProvider);
    if (memberships.isLoading) return const LoadingView();
    if (memberships.error case final error?) {
      return ChatStatus(
        error: error,
        onRetry: () => ref.invalidate(inquiryMembershipsProvider),
      );
    }
    final available = memberships.requireValue;
    if (available.any((band) => band.bandId == widget.target)) {
      return const ChatStatus(error: ChatException(ChatFailure.ownBand));
    }
    final leaders = available.where((band) => band.isLeader).toList();
    if (leaders.isEmpty) {
      return const ChatStatus(error: ChatException(ChatFailure.forbidden));
    }
    final command = ref.watch(chatCommandProvider);
    final selected = leaders.any((band) => band.bandId == _picked)
        ? _picked
        : leaders.length == 1
        ? leaders.single.bandId
        : null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.x3,
      children: [
        const AppModalHeader(
          title: '어느 밴드로 문의할까요?',
          subtitle: '내가 대표자인 밴드만 보여요.',
        ),
        for (final band in leaders)
          Semantics(
            checked: selected == band.bandId,
            inMutuallyExclusiveGroup: true,
            child: AppListRow(
              key: ValueKey('bandInquiry_sender_${band.bandId}'),
              title: band.name,
              onTap: command.isLoading
                  ? null
                  : () => setState(() => _picked = band.bandId),
              trailing: ExcludeSemantics(
                child: IgnorePointer(
                  child: AppRadio(
                    selected: selected == band.bandId,
                    onTap: command.isLoading
                        ? null
                        : () => setState(() => _picked = band.bandId),
                  ),
                ),
              ),
            ),
          ),
        if (command.error case final error?) ChatStatus(error: error),
        AppButton(
          key: const ValueKey('bandInquiry_submit'),
          label: '문의하기',
          loading: command.isLoading,
          onPressed: selected == null || command.isLoading
              ? null
              : () => _submit(selected),
        ),
      ],
    );
  }

  Future<void> _submit(int bandId) async {
    if (!widget.isSameTarget()) {
      Navigator.of(context).pop();
      return;
    }
    final sheet = ModalRoute.of(context);
    final visibility = TickerMode.getValuesNotifier(context);
    final id = await ref
        .read(chatCommandProvider.notifier)
        .createBandInquiry(
          targetBandId: widget.target,
          bandId: bandId,
          canSubmit: () =>
              mounted &&
              sheet?.isCurrent == true &&
              visibility.value.enabled &&
              widget.isSameTarget(),
        );
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return;
    if (id != null) {
      Navigator.of(context).pop(id);
    } else if (ref.read(chatCommandProvider).error case ChatException(
      reason: ChatFailure.ownBand || ChatFailure.forbidden,
    )) {
      ref.invalidate(inquiryMembershipsProvider);
    }
  }
}

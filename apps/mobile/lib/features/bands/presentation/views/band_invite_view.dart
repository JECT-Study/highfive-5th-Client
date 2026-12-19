import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/widgets/app_bottom_sheet.dart';
import '../../../../shared/widgets/app_button.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/band_failure.dart';
import '../../models/band_preview.dart';
import '../view_models/band_join_view_model.dart';
import '../widgets/band_preview_summary.dart';

/// 초대 링크에서 여는 합류 확인 화면. 링크를 여는 것만으로 가입하지 않는다.
class BandInviteView extends StatelessWidget {
  const BandInviteView({
    super.key,
    required this.code,
    required this.onCancel,
    required this.onMembershipConfirmed,
  });

  final String code;
  final VoidCallback onCancel;

  /// 이미 가입한 경우 서버는 멤버 여부만 확인해 주며 밴드 ID는 보내지 않는다.
  /// 기기에 진행 상태를 저장하지 못했을 때만 false를 반환한다.
  final Future<bool> Function(int? bandId) onMembershipConfirmed;

  static const joinButtonKey = ValueKey('band_link_join');
  static const cancelButtonKey = ValueKey('band_link_cancel');
  static const retryButtonKey = ValueKey('band_link_retry');

  @override
  Widget build(BuildContext context) => _InviteContent(
    key: ValueKey(code),
    code: code,
    onCancel: onCancel,
    onMembershipConfirmed: onMembershipConfirmed,
  );
}

class _InviteContent extends ConsumerStatefulWidget {
  const _InviteContent({
    super.key,
    required this.code,
    required this.onCancel,
    required this.onMembershipConfirmed,
  });

  final String code;
  final VoidCallback onCancel;
  final Future<bool> Function(int? bandId) onMembershipConfirmed;

  @override
  ConsumerState<_InviteContent> createState() => _InviteContentState();
}

class _InviteContentState extends ConsumerState<_InviteContent> {
  final _provider = bandInviteViewModelProvider(Object());
  bool _finishing = false;
  bool _saveFailed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _preview();
    });
  }

  void _preview() {
    ref.read(_provider.notifier).previewInvite(widget.code);
  }

  void _cancel() {
    final state = ref.read(_provider);
    if (state.joining || _finishing) return;
    if (!_saveFailed && state.codeFailure == BandFailureReason.alreadyMember) {
      _finish(null);
      return;
    }
    widget.onCancel();
  }

  // 이미 서버에서 확인한 가입은 반복하지 않고 세션 저장과 이동만 재시도한다.
  Future<void> _finish(int? bandId) async {
    if (_finishing) return;
    setState(() {
      _finishing = true;
      _saveFailed = false;
    });
    final saved = await widget.onMembershipConfirmed(bandId);
    if (mounted && !saved) {
      setState(() {
        _finishing = false;
        _saveFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(_provider.select((state) => state.joined), (previous, joined) {
      if (previous == null && joined != null) _finish(joined.id);
    });
    final state = ref.watch(_provider);
    final busy = state.joining || _finishing;
    final error = state.codeFailure ?? state.joinFailure;
    final content = switch ((error, state.band)) {
      _ when _saveFailed => ErrorView(
        message: '밴드에 합류했지만 기기에 저장하지 못했어요. 다시 시도해 주세요.',
        actionKey: BandInviteView.retryButtonKey,
        actionLabel: '다시 저장하기',
        onAction: () => _finish(state.joined?.id),
      ),
      _ when _finishing && state.joined == null => const LoadingView(),
      (final reason?, _) => _failure(
        reason,
        afterJoin: state.joinFailure != null,
      ),
      (_, final band?) => _confirmation(band, busy: busy),
      _ => const LoadingView(),
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _cancel();
      },
      child: Scaffold(
        appBar: AppTopBar(
          title: '밴드 초대',
          leading: AppIconButton(
            icon: const AppIcon(AppIcons.close),
            tooltip: '닫기',
            onPressed: busy ? null : _cancel,
          ),
        ),
        body: SafeArea(child: content),
      ),
    );
  }

  Widget _confirmation(BandPreview band, {required bool busy}) {
    final join = ref.read(_provider.notifier).join;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.x5,
        AppSpacing.x5,
        AppSpacing.x5,
        AppSpacing.x2,
      ),
      child: Column(
        spacing: AppSpacing.x4,
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: AppSpacing.x5,
                children: [
                  const AppModalHeader(
                    title: '이 밴드가 맞나요?',
                    subtitle: '합류하면 바로 밴드의 팀원이 돼요.',
                  ),
                  BandPreviewSummary(band: band),
                ],
              ),
            ),
          ),
          Row(
            spacing: AppSpacing.x2,
            children: [
              Expanded(
                child: AppButton(
                  key: BandInviteView.cancelButtonKey,
                  label: '취소',
                  variant: AppButtonVariant.weak,
                  onPressed: busy ? null : _cancel,
                ),
              ),
              Expanded(
                child: AppButton(
                  key: BandInviteView.joinButtonKey,
                  label: '합류하기',
                  loading: busy,
                  onPressed: busy ? null : join,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _failure(BandFailureReason reason, {required bool afterJoin}) {
    final (message, retry) = switch (reason) {
      BandFailureReason.alreadyMember => ('이미 합류한 밴드예요.', false),
      BandFailureReason.invalidInput || BandFailureReason.inviteNotFound => (
        '유효하지 않은 초대예요. 새 초대 링크를 받아 주세요.',
        false,
      ),
      BandFailureReason.userNotFound => ('로그인이 필요해요. 다시 로그인해 주세요.', false),
      _ when afterJoin => ('합류 여부를 확인하지 못했어요. 다시 확인해 주세요.', true),
      _ => ('밴드 정보를 불러오지 못했어요. 다시 시도해 주세요.', true),
    };
    return ErrorView(
      message: message,
      actionKey: retry
          ? BandInviteView.retryButtonKey
          : BandInviteView.cancelButtonKey,
      actionLabel: retry ? '다시 확인하기' : '닫기',
      onAction: retry ? _preview : _cancel,
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../core/sdk/app_settings.dart';
import '../../../../core/sdk/photo_picker.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_dialog.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../models/feed_failure.dart';
import '../providers/feed_providers.dart';
import '../view_models/feed_post_form_view_model.dart';
import '../widgets/feed_post_form.dart';

/// 피드 글쓰기·수정 (Figma `피드-글쓰기_대표자용` 1372:9660, 팀원용 1372:9727).
///
/// [feedId]가 없으면 새 글, 있으면 그 글 수정이다. 공연을 다시 읽어 대표자이면 "공지로 올리기"를 보인다.
/// 저장하면 [onClose]로 공연 페이지에 돌아가고, 피드 탭은 저장소 변경을 듣고 다시 읽는다.
class FeedPostWriteView extends ConsumerWidget {
  const FeedPostWriteView({
    super.key,
    required this.concertId,
    this.feedId,
    required this.onClose,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 안내한다.
  final int? concertId;
  final int? feedId;
  final VoidCallback onClose;

  static const closeKey = ValueKey('feedPostWrite_close');
  static const submitKey = ValueKey('feedPostWrite_submit');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final concertId = this.concertId;
    final feedId = this.feedId;
    final editing = feedId != null;
    final title = editing ? '글 수정' : '글쓰기';

    Widget scaffold(Widget body, {Widget? trailing}) => Scaffold(
      backgroundColor: context.colors.backgroundNormal,
      appBar: AppTopBar(
        title: title,
        leading: AppIconButton(
          key: closeKey,
          icon: const AppIcon(AppIcons.close),
          tooltip: '닫기',
          onPressed: onClose,
        ),
        trailing: trailing,
      ),
      body: body,
    );

    if (concertId == null) {
      return scaffold(_unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'));
    }
    final writer = ref.watch(feedWriterProvider(concertId));
    final editable = editing
        ? ref.watch(feedPostEditableProvider((concertId, feedId)))
        : null;

    switch (writer) {
      case AsyncValue(error: ApiException(code: 'CONCERT_001')):
        return scaffold(_unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'));
      case AsyncValue(error: ApiException(code: 'AUTH_005')):
        return scaffold(_unavailable('이 공연에 참여한 팀만 글을 쓸 수 있어요.'));
      case AsyncValue(hasError: true, isLoading: false):
        return scaffold(
          ErrorView(
            message: '공연 정보를 불러오지 못했어요. 다시 시도해 주세요.',
            actionLabel: '다시 시도',
            onAction: () => ref.invalidate(feedWriterProvider(concertId)),
          ),
        );
      case AsyncValue(value: final writer?, isLoading: false):
        if (editable != null) {
          if (editable.isLoading) return scaffold(const LoadingView());
          final post = editable.value;
          if (post == null || !post.isMine) {
            return scaffold(_unavailable('고칠 수 있는 글을 찾지 못했어요.'));
          }
        }
        final provider = editing
            ? feedPostEditProvider((concertId, feedId))
            : feedPostCreateProvider(concertId);
        return _Form(
          provider: provider,
          writer: writer,
          editing: editing,
          onClose: onClose,
          scaffold: scaffold,
        );
      default:
        return scaffold(const LoadingView());
    }
  }

  static Widget _unavailable(String message) => Center(
    child: Padding(
      padding: const EdgeInsets.all(AppSpacing.x5),
      child: Text(message, textAlign: TextAlign.center),
    ),
  );
}

/// 공연·글을 읽은 뒤의 폼. 저장·실패·사진 권한을 듣고 안내한다.
class _Form extends ConsumerWidget {
  const _Form({
    required this.provider,
    required this.writer,
    required this.editing,
    required this.onClose,
    required this.scaffold,
  });

  final NotifierProvider<FeedPostFormViewModel, FeedPostFormState> provider;
  final FeedWriter writer;
  final bool editing;
  final VoidCallback onClose;
  final Widget Function(Widget body, {Widget? trailing}) scaffold;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(provider, (previous, next) {
      if (next.saved && !(previous?.saved ?? false)) onClose();
      if (next.failure != null && previous?.failure == null) {
        _showFailure(context, ref, next.failure!);
      }
      if (next.photoDenied != null && previous?.photoDenied == null) {
        _showPhotoDenied(context, ref, next.photoDenied!);
      }
    });
    final state = ref.watch(provider);
    final viewModel = ref.read(provider.notifier);
    return scaffold(
      FeedPostForm(
        provider: provider,
        isHostLeader: writer.isHostLeader,
        myBands: writer.bands,
      ),
      trailing: _SubmitButton(
        label: editing ? '저장' : '올리기',
        loading: state.submitting,
        onPressed: state.canSubmit
            ? () => viewModel.submit(writer.bands)
            : null,
      ),
    );
  }

  void _showFailure(
    BuildContext context,
    WidgetRef ref,
    FeedFailureReason reason,
  ) {
    final message = switch (reason) {
      FeedFailureReason.invalid => '입력한 내용을 다시 확인해 주세요.',
      FeedFailureReason.forbidden =>
        editing ? '내가 쓴 글만 고칠 수 있어요.' : '이 공연에 참여한 팀만 글을 쓸 수 있어요.',
      FeedFailureReason.concertMissing => '공연을 찾을 수 없어요.',
      FeedFailureReason.postMissing => '이미 삭제된 글이에요.',
      FeedFailureReason.commentMissing || FeedFailureReason.failed =>
        editing
            ? '잠시 후 다시 시도해 주세요.'
            // 응답만 못 받았을 수 있다. 같은 글이 두 번 올라가지 않게 먼저 확인하게 한다.
            : '잠시 후 다시 시도해 주세요. 글이 이미 올라갔을 수 있으니 피드를 먼저 확인해 주세요.',
    };
    showAppDialog(
      context,
      title: editing ? '글을 고치지 못했어요' : '글을 올리지 못했어요',
      message: message,
      confirmLabel: '확인',
    ).then((_) {
      if (context.mounted) ref.read(provider.notifier).dismissFailure();
    });
  }

  Future<void> _showPhotoDenied(
    BuildContext context,
    WidgetRef ref,
    PhotoSource source,
  ) async {
    final camera = source == PhotoSource.camera;
    final openSettings = await showAppDialog(
      context,
      title: camera ? '카메라 권한이 필요해요' : '사진 접근 권한이 필요해요',
      message: camera ? '설정에서 카메라 접근을 허용해 주세요.' : '설정에서 사진 접근을 허용해 주세요.',
      confirmLabel: '설정 열기',
      cancelLabel: '닫기',
    );
    if (context.mounted) ref.read(provider.notifier).acknowledgePhotoDenied();
    if (openSettings) await openAppSettings();
  }
}

/// 상단 바 오른쪽 "올리기" 글자 버튼 (Figma: 켜지면 진한 글자, 꺼지면 회색).
class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(horizontal: AppSpacing.x5),
        child: SizedBox.square(
          dimension: 18,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return Semantics(
      button: true,
      enabled: onPressed != null,
      child: InkWell(
        key: FeedPostWriteView.submitKey,
        onTap: onPressed,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x5,
            vertical: AppSpacing.x2_5,
          ),
          child: Text(
            label,
            style: context.textStyles.body1Bold.copyWith(
              color: onPressed == null
                  ? colors.labelDisable
                  : colors.labelStrong,
            ),
          ),
        ),
      ),
    );
  }
}

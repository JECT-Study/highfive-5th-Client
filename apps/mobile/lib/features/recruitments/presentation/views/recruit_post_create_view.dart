import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/error/app_exception.dart';
import '../../../../shared/theme/app_colors.dart';
import '../../../../shared/theme/app_radius.dart';
import '../../../../shared/theme/app_spacing.dart';
import '../../../../shared/theme/app_typography.dart';
import '../../../../shared/widgets/app_icon.dart';
import '../../../../shared/widgets/app_top_bar.dart';
import '../../../../shared/widgets/error_view.dart';
import '../../../../shared/widgets/loading_view.dart';
import '../../../performances/models/concert_detail.dart';
import '../providers/recruit_post_providers.dart';
import '../view_models/recruit_post_form_view_model.dart';
import '../widgets/recruit_post_form.dart';

/// 모집 공고 작성 (Figma `모집 공고작성` 1760:8662, 성공 알림 1760:11329).
///
/// 공연 페이지의 "모집 공고 올리기" → "네, 불러올게요"로 들어온다. 공연을 다시 읽어 주최 대표자이고
/// 공고가 없을 때만 폼을 보인다. 생성 성공 알림 뒤 [onCreated]로 공연 정보에 돌아간다.
class RecruitPostCreateView extends ConsumerStatefulWidget {
  const RecruitPostCreateView({
    super.key,
    required this.concertId,
    required this.onClose,
    required this.onCreated,
    this.onPostCreated,
  });

  /// 주소의 공연 ID. null이면 주소가 잘못된 것으로 보고 요청 없이 없는 공연 안내를 보인다.
  final int? concertId;

  /// 공연 페이지로 돌아간다. 공고 상태가 바뀌었을 수 있어 공연 페이지가 다시 읽는다.
  final VoidCallback onClose;
  final VoidCallback onCreated;

  /// 생성이 확정된 즉시 한 번 부른다. 성공 알림 중에 화면을 떠나도 [onCreated]와 달리 건너뛰지 않는다.
  final VoidCallback? onPostCreated;

  static const formKey = ValueKey('recruitPostCreate_form');
  static const successNoticeKey = ValueKey('recruitPostCreate_successNotice');
  static const successNoticeDuration = Duration(seconds: 3);

  @override
  ConsumerState<RecruitPostCreateView> createState() =>
      _RecruitPostCreateViewState();
}

class _RecruitPostCreateViewState extends ConsumerState<RecruitPostCreateView> {
  Timer? _noticeTimer;
  bool _showNotice = false;
  ({ConcertDetail concert, int postId})? _saved;

  bool _accessLost(AsyncValue<ConcertDetail> state) => switch (state) {
    AsyncValue(error: ApiException(code: 'AUTH_005' || 'CONCERT_001')) => true,
    _ => false,
  };

  void _cancelNotice() {
    _noticeTimer?.cancel();
    _noticeTimer = null;
    _showNotice = false;
    _saved = null;
  }

  @override
  void didUpdateWidget(RecruitPostCreateView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.concertId != widget.concertId) _cancelNotice();
  }

  @override
  void dispose() {
    _cancelNotice();
    super.dispose();
  }

  void _created(ConcertDetail concert, int postId) {
    if (_saved != null ||
        !mounted ||
        widget.concertId != concert.concertId ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    if (_accessLost(ref.read(recruitPostConcertProvider(concert.concertId)))) {
      return;
    }
    final provider = recruitPostCreateProvider(concert.concertId);
    final operation = ref.read(provider.notifier);
    if (ref.read(provider).recruitPostId != postId) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _saved = (concert: concert, postId: postId);
      _showNotice = true;
    });
    widget.onPostCreated?.call();
    _noticeTimer = Timer(RecruitPostCreateView.successNoticeDuration, () {
      if (!mounted) return;
      final current =
          widget.concertId == concert.concertId &&
          ModalRoute.of(context)?.isCurrent == true &&
          !_accessLost(
            ref.read(recruitPostConcertProvider(concert.concertId)),
          ) &&
          identical(ref.read(provider.notifier), operation) &&
          ref.read(provider).recruitPostId == postId;
      _noticeTimer = null;
      setState(() => _showNotice = false);
      if (current) widget.onCreated();
    });
  }

  @override
  Widget build(BuildContext context) {
    final concertId = widget.concertId;
    if (concertId != null) {
      ref.listen(recruitPostConcertProvider(concertId), (previous, next) {
        if (_saved != null && _accessLost(next)) setState(_cancelNotice);
      });
      ref.listen(recruitPostCreateProvider(concertId), (previous, next) {
        if (_saved case final saved? when next.recruitPostId != saved.postId) {
          setState(_cancelNotice);
        }
      });
    }
    final concertState = concertId == null
        ? null
        : ref.watch(recruitPostConcertProvider(concertId));
    // 재조회 대기에는 폼을 유지하지만, 접근 권한 회수·공연 삭제는 이전 내용을 가린다.
    final saved = _saved;
    final body = switch (concertState) {
      null => _unavailable('공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.'),
      AsyncValue(error: ApiException(code: 'CONCERT_001')) => _unavailable(
        '공연을 찾을 수 없어요. 삭제됐거나 주소가 바뀌었을 수 있어요.',
      ),
      AsyncValue(error: ApiException(code: 'AUTH_005')) => _unavailable(
        '이 공연에 참여한 팀만 볼 수 있어요.',
      ),
      _ when saved != null => _form(saved.concert),
      AsyncValue(hasError: true, isLoading: false) => ErrorView(
        message: '공연 정보를 불러오지 못했어요. 다시 시도해 주세요.',
        actionLabel: '다시 시도',
        onAction: () => ref.invalidate(recruitPostConcertProvider(concertId!)),
      ),
      AsyncValue(value: final concert?, isLoading: false) => switch (concert) {
        ConcertDetail(recruitment: _?) => _unavailable('이미 모집 공고가 있는 공연이에요.'),
        ConcertDetail(myPermissions: ConcertPermissions(isHostLeader: false)) =>
          _unavailable('주최 팀 대표자만 모집 공고를 올릴 수 있어요.'),
        _ => _form(concert),
      },
      _ => const LoadingView(),
    };
    return Stack(
      fit: StackFit.expand,
      children: [
        AbsorbPointer(
          absorbing: _showNotice,
          child: Scaffold(
            backgroundColor: context.colors.backgroundNormal,
            appBar: AppTopBar(
              title: '모집 공고 작성',
              leading: AppIconButton(
                key: const ValueKey('recruitPostCreate_close'),
                icon: const AppIcon(AppIcons.close),
                tooltip: '닫기',
                onPressed: widget.onClose,
              ),
            ),
            body: SafeArea(top: false, child: body),
          ),
        ),
        if (_showNotice)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.x5,
                  AppSpacing.x1_5,
                  AppSpacing.x5,
                  0,
                ),
                child: const _SuccessNotice(),
              ),
            ),
          ),
      ],
    );
  }

  Widget _form(ConcertDetail concert) => RecruitPostForm(
    key: RecruitPostCreateView.formKey,
    provider: recruitPostCreateProvider(concert.concertId),
    performDate: switch (concert.performDate) {
      final date? => DateTime.tryParse(date),
      null => null,
    },
    submitLabel: '공고 올리기',
    onClose: widget.onClose,
    onSaved: (postId) => _created(concert, postId),
  );

  Widget _unavailable(String message) => ErrorView(
    message: message,
    actionLabel: '공연 페이지로',
    onAction: widget.onClose,
  );
}

class _SuccessNotice extends StatelessWidget {
  const _SuccessNotice();

  // Figma 1760:11399: 앞뒤 슬롯은 24, 슬롯 안 원형 체크는 20이다.
  static const _iconSlotSize = 24.0;
  static const _checkIconSize = 20.0;

  @override
  Widget build(BuildContext context) => Semantics(
    key: RecruitPostCreateView.successNoticeKey,
    container: true,
    liveRegion: true,
    label: '공고가 등록됐어요.',
    excludeSemantics: true,
    child: Material(
      type: MaterialType.transparency,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: context.colors.primaryTintSurface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.x3,
            vertical: AppSpacing.x2_5,
          ),
          child: Row(
            spacing: AppSpacing.x1,
            children: [
              const SizedBox(
                width: _iconSlotSize,
                height: _iconSlotSize,
                child: Center(
                  child: AppIcon(
                    AppIcons.entryCheckCircle,
                    size: _checkIconSize,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  '공고가 등록됐어요.',
                  style: context.textStyles.body1Regular.copyWith(
                    color: context.colors.statusPositive,
                  ),
                ),
              ),
              const SizedBox(width: _iconSlotSize),
            ],
          ),
        ),
      ),
    ),
  );
}

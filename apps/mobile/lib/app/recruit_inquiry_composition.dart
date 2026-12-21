import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../features/chat/presentation/view_models/chat_command_view_model.dart';
import '../features/chat/presentation/widgets/chat_status.dart';
import '../features/performances/models/host_band.dart';
import '../features/performances/models/my_concert.dart'
    show isConcertRegionCode;
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../features/performances/presentation/widgets/host_band_picker_sheet.dart';
import '../features/recruitments/models/recruit_post_detail.dart';
import '../features/recruitments/presentation/providers/recruit_post_providers.dart';
import '../features/recruitments/presentation/view_models/recruit_post_detail_view_model.dart';
import '../features/recruitments/presentation/views/recruit_post_detail_view.dart';
import '../shared/utils/date_format.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/empty_view.dart';
import 'chat_composition.dart';
import 'providers.dart';

final _linkedInquiryPostProvider = FutureProvider.autoDispose
    .family<RecruitPostDetail, int>(
      (ref, postId) async {
        ref.watch(chatRepositoryProvider);
        return ref.watch(recruitPostRepositoryProvider).fetchDetail(postId);
      },
      retry: (_, _) => null,
      dependencies: [chatRepositoryProvider, recruitPostRepositoryProvider],
    );

/// 공고 연결 정보를 못 읽어도 문의 채팅은 계속 이용할 수 있다.
final inquiryPostDetailsProvider = Provider.autoDispose
    .family<List<String>, int>((ref, postId) {
      final post = ref.watch(_linkedInquiryPostProvider(postId)).asData?.value;
      if (post == null || post.recruitPostId != postId || post.isFixture) {
        return const [];
      }
      final concert = post.concert;
      var region = concert.region;
      if (isConcertRegionCode(region)) {
        final regions = ref.watch(recruitRegionsProvider).asData?.value;
        region = regions
            ?.where((item) => item.code == region)
            .firstOrNull
            ?.name;
      }
      return [
        ?formatLocalMonthDay(concert.performDate),
        if (region != null && region.isNotEmpty) region,
        if (concert.place case final place? when place.isNotEmpty) place,
      ];
    }, dependencies: [_linkedInquiryPostProvider, recruitRegionsProvider]);

/// 모집 공고의 문의 권한, 현재 세션의 대표 밴드, 채팅방 생성을 한 경로로 연결한다.
class RecruitInquiryComposition extends StatelessWidget {
  const RecruitInquiryComposition({
    super.key,
    required this.recruitPostId,
    required this.onBack,
    required this.onEdit,
    required this.onOpenRoom,
    this.onOpenReceivedInquiries,
    this.onOpenBand,
  });

  final int? recruitPostId;
  final VoidCallback onBack;
  final Future<void> Function(int concertId, int postId) onEdit;
  final ValueChanged<String> onOpenRoom;
  final VoidCallback? onOpenReceivedInquiries;
  final ValueChanged<int>? onOpenBand;

  @override
  Widget build(BuildContext context) => ProviderScope(
    overrides: [
      chatRepositoryProvider.overrideWith(
        (ref) => ref.watch(chatRemoteRepositoryProvider),
      ),
    ],
    child: Consumer(
      key: ValueKey(recruitPostId),
      builder: (context, ref, _) => RecruitPostDetailView(
        recruitPostId: recruitPostId,
        onBack: onBack,
        onEdit: onEdit,
        onOpenReceivedInquiries: onOpenReceivedInquiries,
        onOpenBand: onOpenBand,
        onInquire: (post) => _inquire(context, ref, post.recruitPostId),
      ),
    ),
  );

  Future<void> _inquire(BuildContext context, WidgetRef ref, int postId) async {
    if (recruitPostId != postId) return;
    final session = ref.read(chatRepositoryProvider);
    final page = ModalRoute.of(context);
    final post = recruitPostDetailProvider(postId);
    bool isCurrent() {
      final current = ref.read(post).post;
      return page?.isCurrent == true &&
          identical(session, ref.read(chatRepositoryProvider)) &&
          current != null &&
          current.recruitPostId == postId &&
          current.acceptsInquiry;
    }

    if (session == null) {
      await _showError(context, const ChatException(ChatFailure.unavailable));
      return;
    }
    final analytics = ref.read(analyticsProvider)
      ..track('recruit_inquiry_started', {'recruit_post_id': postId});
    // 버튼을 누른 시점부터 조회·선택·전송이 끝날 때까지만 같은 목록과 명령을 유지한다.
    ref.invalidate(hostBandsProvider);
    final bands = ref.listenManual(hostBandsProvider, (_, _) {});
    final command = ref.listenManual(chatCommandProvider, (_, _) {});
    Future<List<HostBand>?> loadSenders({bool refresh = false}) async {
      try {
        final request = refresh
            ? ref.refresh(hostBandsProvider.future)
            : ref.read(hostBandsProvider.future);
        return (await request).where((band) => band.isInquirySender).toList();
      } catch (error) {
        if (context.mounted && isCurrent()) {
          await _showError(
            context,
            error,
            fallbackMessage: '밴드 목록을 불러오지 못했어요. 다시 시도해 주세요.',
          );
        }
        return null;
      }
    }

    try {
      final available = await loadSenders();
      if (available == null || !context.mounted || !isCurrent()) return;
      if (available.isEmpty) {
        await showAppBottomSheet<void>(
          context,
          builder: (_) => const EmptyView(message: '문의할 수 있는 대표 밴드가 없어요.'),
        );
        return;
      }

      final HostBand sender;
      if (available.length == 1) {
        sender = available.single;
      } else {
        final container = ProviderScope.containerOf(context, listen: false);
        final picked = await showAppBottomSheet<HostBand>(
          context,
          scrollable: true,
          builder: (_) => UncontrolledProviderScope(
            container: container,
            child: _InquiryBandSheet(postId: postId, session: session),
          ),
        );
        if (picked == null || !context.mounted || !isCurrent()) return;
        sender = picked;
        // 선택 중 대표 권한이 바뀌었다면, 다른 밴드로 대체해 보내지 않는다.
        final latest = await loadSenders(refresh: true);
        if (latest == null || !context.mounted || !isCurrent()) return;
        if (!latest.any((band) => band.id == sender.id)) {
          await _showError(context, const ChatException(ChatFailure.forbidden));
          return;
        }
      }
      final room = await ref
          .read(chatCommandProvider.notifier)
          .createInquiry(recruitPostId: '$postId', bandId: '${sender.id}');
      if (!context.mounted || !isCurrent()) return;
      if (room != null) {
        analytics.track('recruit_inquiry_sent', {'recruit_post_id': postId});
        onOpenRoom(room);
      } else if (command.read().error case final error?) {
        await _showError(context, error);
      }
    } finally {
      command.close();
      bands.close();
    }
  }

  Future<void> _showError(
    BuildContext context,
    Object error, {
    String? fallbackMessage,
  }) => showAppBottomSheet<void>(
    context,
    builder: (_) => ChatStatus(
      error: error,
      fallbackMessage: fallbackMessage ?? '문의를 보내지 못했어요. 다시 시도해 주세요.',
    ),
  );
}

class _InquiryBandSheet extends ConsumerWidget {
  const _InquiryBandSheet({required this.postId, required this.session});

  final int postId;
  final ChatRepository session;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!identical(session, ref.watch(chatRepositoryProvider))) {
      return const ChatStatus(error: ChatException(ChatFailure.sessionEnded));
    }
    if (ref.watch(recruitPostDetailProvider(postId)).post?.acceptsInquiry !=
        true) {
      return const ChatStatus(error: ChatException(ChatFailure.postClosed));
    }
    return HostBandPickerSheet(
      onInquire: (band) {
        if (ModalRoute.of(context)?.isCurrent == true) {
          Navigator.of(context).pop(band);
        }
      },
    );
  }
}

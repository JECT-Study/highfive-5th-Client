import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../features/chat/data/repositories/chat_repository.dart';
import '../features/chat/models/chat_room.dart';
import '../features/chat/presentation/providers/chat_providers.dart';
import '../features/chat/presentation/view_models/chat_command_view_model.dart';
import '../features/chat/presentation/widgets/chat_status.dart';
import '../features/performances/presentation/providers/concert_creation_providers.dart';
import '../features/performances/presentation/widgets/host_band_picker_sheet.dart';
import '../features/recruitments/presentation/view_models/recruit_post_detail_view_model.dart';
import '../features/recruitments/presentation/views/recruit_post_detail_view.dart';
import '../shared/widgets/app_bottom_sheet.dart';
import '../shared/widgets/loading_view.dart';
import 'chat_composition.dart';

/// 모집 공고의 문의 권한, 현재 세션의 대표 밴드, 채팅방 생성을 한 경로로 연결한다.
class RecruitInquiryComposition extends ConsumerWidget {
  const RecruitInquiryComposition({
    super.key,
    required this.recruitPostId,
    required this.onBack,
    required this.onEdit,
    required this.onOpenRoom,
    this.onOpenBand,
  });

  final int? recruitPostId;
  final VoidCallback onBack;
  final Future<void> Function(int concertId, int postId) onEdit;
  final ValueChanged<String> onOpenRoom;
  final ValueChanged<int>? onOpenBand;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RecruitPostDetailView(
      recruitPostId: recruitPostId,
      onBack: onBack,
      onEdit: onEdit,
      onOpenBand: onOpenBand,
      onInquire: (post) async {
        final repository = ref.read(chatRemoteRepositoryProvider);
        final room = await showAppBottomSheet<String>(
          context,
          scrollable: true,
          builder: (_) => ProviderScope(
            overrides: [chatRepositoryProvider.overrideWithValue(repository)],
            child: _InquiryBandSheet(
              postId: post.recruitPostId,
              repository: repository,
            ),
          ),
        );
        if (room != null &&
            context.mounted &&
            identical(repository, ref.read(chatRemoteRepositoryProvider))) {
          onOpenRoom(room);
        }
      },
    );
  }
}

class _InquiryBandSheet extends ConsumerWidget {
  const _InquiryBandSheet({required this.postId, required this.repository});

  final int postId;
  final ChatRepository? repository;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (repository == null) {
      return const ChatStatus(error: ChatException(ChatFailure.unavailable));
    }
    if (!identical(repository, ref.watch(chatRemoteRepositoryProvider))) {
      return const ChatStatus(error: ChatException(ChatFailure.sessionEnded));
    }
    final postProvider = recruitPostDetailProvider(postId);
    final post = ref.watch(postProvider).post;
    if (post == null || post.recruitPostId != postId || !post.acceptsInquiry) {
      return const ChatStatus(error: ChatException(ChatFailure.postClosed));
    }
    final command = ref.watch(chatCommandProvider);
    if (command.isLoading) return const LoadingView();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (command.error case final error?) ChatStatus(error: error),
        HostBandPickerSheet(
          onInquire: (band) async {
            if (band.isFixture ||
                band.id <= 0 ||
                !identical(
                  repository,
                  ref.read(chatRemoteRepositoryProvider),
                ) ||
                ref.read(hostBandsProvider).asData?.value.contains(band) !=
                    true ||
                ref.read(postProvider).post?.acceptsInquiry != true) {
              return;
            }
            final id = await ref
                .read(chatCommandProvider.notifier)
                .createInquiry(recruitPostId: '$postId', bandId: '${band.id}');
            if (id != null &&
                context.mounted &&
                ModalRoute.of(context)?.isCurrent == true &&
                identical(repository, ref.read(chatRemoteRepositoryProvider))) {
              Navigator.of(context).pop(id);
            }
          },
        ),
      ],
    );
  }
}

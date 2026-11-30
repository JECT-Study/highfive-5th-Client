import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/local_ticket_account_owner_repository.dart';
import '../../models/ticket_account_owner.dart';
import '../view_models/ticket_account_owner_view_model.dart';
import 'ticket_page_providers.dart';

/// 프리뷰 ProviderScope가 저장소 수명과 공연별 단일 담당자를 소유한다.
final ticketAccountOwnerRepositoryProvider =
    Provider<LocalTicketAccountOwnerRepository>((ref) {
      ref.watch(ticketPageRepositoryProvider);
      final repository = LocalTicketAccountOwnerRepository();
      ref.onDispose(repository.dispose);
      return repository;
    }, dependencies: [ticketPageRepositoryProvider]);

/// 화면 갱신용. 입금 명령 경계에서는 저장소의 resolveActor를 다시 호출한다.
final ticketAccountActorProvider = Provider.autoDispose
    .family<TicketAccountActor, TicketOwnerScope>((ref, scope) {
      return ref.watch(ticketAccountOwnerProvider(scope)).snapshot.actor;
    }, dependencies: [ticketAccountOwnerProvider]);

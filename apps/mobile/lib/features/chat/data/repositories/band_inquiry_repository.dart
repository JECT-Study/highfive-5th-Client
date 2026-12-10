import '../../../performances/models/my_band_membership.dart';
import '../../models/chat_room.dart';

typedef InquiryBandMembership = MyBandMembership;

/// 전송 직전 자동으로 결정할 수 없었던 대표 밴드의 최신 소속 목록.
class BandInquirySelectionRequired extends ChatException {
  const BandInquirySelectionRequired(this.memberships)
    : super(ChatFailure.senderBandRequired);
  final List<InquiryBandMembership> memberships;
}

/// 공고와 관계없는 밴드 프로필 문의. 현재 로그인 세션에서 자기 소속을 다시 확인한다.
abstract interface class BandInquiryRepository {
  Future<List<InquiryBandMembership>> fetchInquiryBands();

  /// 전송 직전에 호출자가 떠났으면 null을 반환한다.
  Future<String?> createBandInquiry({
    required int targetBandId,
    required int bandId,
    bool requireSingleLeader = false,
    bool Function()? canSubmit,
  });
}

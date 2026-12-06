import '../../../performances/models/my_band_membership.dart';

typedef InquiryBandMembership = MyBandMembership;

/// 공고와 관계없는 밴드 프로필 문의. 현재 로그인 세션에서 자기 소속을 다시 확인한다.
abstract interface class BandInquiryRepository {
  Future<List<InquiryBandMembership>> fetchInquiryBands();

  Future<String> createBandInquiry({
    required int targetBandId,
    required int bandId,
  });
}

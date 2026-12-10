/// 칩·목록 하나. [code]는 생성 API로 보내고 [label]은 화면에 보인다.
typedef BandOption = ({String code, String label});

/// 밴드 정보 화면의 선택지
/// (`GET /api/v1/codes?types=GENRE,POSITION,CAREER_LEVEL,REGION`, docs/api/band-create.md).
/// 서버가 준 순서대로 보인다.
typedef BandOptions = ({
  List<BandOption> genres,
  List<BandOption> positions,
  List<BandOption> careerLevels,
  List<BandOption> regions,
});

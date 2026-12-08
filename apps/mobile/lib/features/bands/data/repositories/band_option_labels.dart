import '../../models/band_options.dart';

// 서버 코드 → 표시 이름 (`GET /api/v1/codes`의 선택지로 찾는다).
// 밴드 프로필과 코드 합류 확인이 같이 쓴다.

/// 앱이 모르는 코드(서버에 새로 생긴 값)는 null이다. 코드 글자를 그대로 보이지 않는다.
String? bandOptionLabel(String? code, List<BandOption> options) {
  for (final option in options) {
    if (option.code == code) return option.label;
  }
  return null;
}

/// 코드 목록 → 표시 이름. 직접 입력 코드는 사용자가 쓴 값(없으면 선택지 이름)을 쓴다.
/// 앱이 모르는 코드는 뺀다.
List<String> bandOptionLabels(
  List<String> codes,
  List<BandOption> options,
  String customCode,
  String? customName,
) => [
  for (final code in codes)
    if (code == customCode && (customName?.trim() ?? '').isNotEmpty)
      customName!.trim()
    else
      ?bandOptionLabel(code, options),
];

/// 연주 기간 코드 → `1~3년 연주`.
String? bandCareerLevelLabel(String? code, List<BandOption> careerLevels) =>
    switch (bandOptionLabel(code, careerLevels)) {
      final label? => '$label 연주',
      null => null,
    };

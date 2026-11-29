/// 밴드 이름·직접입력·팀원 수·소개 규칙 (docs/api/band-create.md). 서버와 같은 규칙으로 버튼을 막는다.
/// 최종 판단은 서버가 한다.
library;

import 'band_name_check_result.dart';

/// 완성형 한글·영문·숫자만.
final _allowed = RegExp(r'^[가-힣a-zA-Z0-9]+$');

const bandNameMaxLength = 10;
const customNameMaxLength = 10;

/// Figma는 2에서 "−"를 비활성으로 그렸다. 서버는 1부터 받는다 (docs/api/band-create.md "확인 필요").
const memberCountMin = 2;
const memberCountMax = 20;
const introductionMaxLength = 200;

/// 밴드 이름 형식 검사. 맞으면 null, 틀리면 이유
/// ([BandNameCheckResult.invalidCharacter] 먼저, 그다음 [BandNameCheckResult.invalidLength]).
/// 1~10자이고 공백·이모지·특수문자·조합이 끝나지 않은 자음·모음은 허용하지 않는다. 중복 여부는 서버가 본다.
BandNameCheckResult? validateBandName(String value) {
  if (!_allowed.hasMatch(value)) return BandNameCheckResult.invalidCharacter;
  if (value.length > bandNameMaxLength) {
    return BandNameCheckResult.invalidLength;
  }
  return null;
}

/// 장르·포지션 직접입력 값. 앞뒤 공백을 빼고 1~10자, 한글·영문·숫자만.
bool isValidCustomName(String value) {
  final trimmed = value.trim();
  return trimmed.length <= customNameMaxLength && _allowed.hasMatch(trimmed);
}

/// 방 코드 길이. 영문 대문자+숫자 4자리 (docs/api/band-join.md).
const inviteCodeLength = 4;

final _inviteCodeDisallowed = RegExp('[^A-Z0-9]');

/// 입력을 방 코드 모양으로 맞춘다: 대문자로 바꾸고, 영문·숫자가 아닌 글자는 빼고, 4자리까지만.
String normalizeInviteCode(String value) {
  final code = value.toUpperCase().replaceAll(_inviteCodeDisallowed, '');
  return code.length > inviteCodeLength
      ? code.substring(0, inviteCodeLength)
      : code;
}

/// 4자리가 다 찼다. 있는 코드인지는 서버가 본다.
bool isCompleteInviteCode(String code) =>
    code.length == inviteCodeLength && !_inviteCodeDisallowed.hasMatch(code);

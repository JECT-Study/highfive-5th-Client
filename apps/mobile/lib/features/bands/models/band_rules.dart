/// 밴드 이름·직접입력·소개 규칙 (docs/api/band-create.md). 서버와 같은 규칙으로 버튼을 막는다.
/// 최종 판단은 서버가 한다.
library;

enum BandNameProblem { invalidCharacter, invalidLength }

final _allowedBandName = RegExp(r'^[가-힣a-zA-Z0-9 ]+$');
final _allowedCustomName = RegExp(r'^[가-힣a-zA-Z0-9]+$');

const bandNameMaxLength = 20;
const customNameMaxLength = 10;

const introductionMaxLength = 200;

/// 밴드 사진 한 장 최대 크기 (업로드 URL 발급 규칙, 10MB).
const bandPhotoMaxBytes = 10 * 1024 * 1024;

/// 밴드 이름은 앞뒤 공백을 뺀 뒤 1~20자이며 내부 공백을 허용한다.
BandNameProblem? validateBandName(String value) {
  final name = value.trim();
  if (name.isEmpty || name.length > bandNameMaxLength) {
    return BandNameProblem.invalidLength;
  }
  if (!_allowedBandName.hasMatch(name)) return BandNameProblem.invalidCharacter;
  return null;
}

/// 장르·포지션 직접입력 값. 앞뒤 공백을 빼고 1~10자, 한글·영문·숫자만.
bool isValidCustomName(String value) {
  final trimmed = value.trim();
  return trimmed.length <= customNameMaxLength &&
      _allowedCustomName.hasMatch(trimmed);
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

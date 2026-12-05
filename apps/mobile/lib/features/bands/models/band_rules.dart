/// 밴드 이름·직접입력·소개 규칙 (docs/api/band-create.md). 서버와 같은 규칙으로 버튼을 막는다.
/// 최종 판단은 서버가 한다.
library;

enum BandNameProblem { invalidCharacter, invalidLength }

final _allowedBandName = RegExp(r'^[가-힣a-zA-Z0-9 ]+$');
final _allowedCustomName = RegExp(r'^[가-힣a-zA-Z0-9]+$');

const bandNameMaxLength = 20;
const customNameMaxLength = 10;

const introductionMaxLength = 200;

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

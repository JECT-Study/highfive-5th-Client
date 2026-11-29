// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_create_view_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandCreateState implements DiagnosticableTreeMixin {

 String get name;/// [name]의 확인 결과. 형식 오류는 입력이 멈추면 검사기가,
/// 중복 여부는 "중복 확인" 버튼으로 서버가 정한다. 이름을 고치면 null.
 BandNameCheckResult? get nameCheck;/// "중복 확인"으로 [name]을 서버에 묻는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
 bool get checkingName;/// "중복 확인"이 실패한 이유 (연결 실패 등). 화면은 입력칸 아래에 보이고, 버튼을 다시 누를 수 있다.
/// 생성 실패([failure])와 따로 둔다.
 BandFailureReason? get nameCheckFailure;/// 고른 순서대로.
 List<String> get genreCodes; String get genreCustomName;/// 하나만 고른다.
 String? get careerLevel; int get memberCount;/// 고른 순서대로.
 List<String> get positionCodes; String get positionCustomName;/// 시·도 하나.
 String? get regionCode;/// 선택. 최대 200자.
 String get introduction;/// 만드는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
 bool get creating;/// 마지막 생성이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
 BandFailureReason? get failure;/// 만든 밴드 (방 코드 포함). 화면은 이 값이 생기면 방 코드 안내로 넘어간다.
 CreatedBand? get created;
/// Create a copy of BandCreateState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandCreateStateCopyWith<BandCreateState> get copyWith => _$BandCreateStateCopyWithImpl<BandCreateState>(this as BandCreateState, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as BandCreateState;
  properties
    ..add(DiagnosticsProperty('type', 'BandCreateState'))
    ..add(DiagnosticsProperty('name', _this.name))..add(DiagnosticsProperty('nameCheck', _this.nameCheck))..add(DiagnosticsProperty('checkingName', _this.checkingName))..add(DiagnosticsProperty('nameCheckFailure', _this.nameCheckFailure))..add(DiagnosticsProperty('genreCodes', _this.genreCodes))..add(DiagnosticsProperty('genreCustomName', _this.genreCustomName))..add(DiagnosticsProperty('careerLevel', _this.careerLevel))..add(DiagnosticsProperty('memberCount', _this.memberCount))..add(DiagnosticsProperty('positionCodes', _this.positionCodes))..add(DiagnosticsProperty('positionCustomName', _this.positionCustomName))..add(DiagnosticsProperty('regionCode', _this.regionCode))..add(DiagnosticsProperty('introduction', _this.introduction))..add(DiagnosticsProperty('creating', _this.creating))..add(DiagnosticsProperty('failure', _this.failure))..add(DiagnosticsProperty('created', _this.created));
}

@override
bool operator ==(Object other) {
  final _this = this as BandCreateState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandCreateState&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.nameCheck, _this.nameCheck) || other.nameCheck == _this.nameCheck)&&(identical(other.checkingName, _this.checkingName) || other.checkingName == _this.checkingName)&&(identical(other.nameCheckFailure, _this.nameCheckFailure) || other.nameCheckFailure == _this.nameCheckFailure)&&const DeepCollectionEquality().equals(other.genreCodes, _this.genreCodes)&&(identical(other.genreCustomName, _this.genreCustomName) || other.genreCustomName == _this.genreCustomName)&&(identical(other.careerLevel, _this.careerLevel) || other.careerLevel == _this.careerLevel)&&(identical(other.memberCount, _this.memberCount) || other.memberCount == _this.memberCount)&&const DeepCollectionEquality().equals(other.positionCodes, _this.positionCodes)&&(identical(other.positionCustomName, _this.positionCustomName) || other.positionCustomName == _this.positionCustomName)&&(identical(other.regionCode, _this.regionCode) || other.regionCode == _this.regionCode)&&(identical(other.introduction, _this.introduction) || other.introduction == _this.introduction)&&(identical(other.creating, _this.creating) || other.creating == _this.creating)&&(identical(other.failure, _this.failure) || other.failure == _this.failure)&&(identical(other.created, _this.created) || other.created == _this.created));
}


@override
int get hashCode {
  final _this = this as BandCreateState;
  return Object.hash(runtimeType,_this.name,_this.nameCheck,_this.checkingName,_this.nameCheckFailure,const DeepCollectionEquality().hash(_this.genreCodes),_this.genreCustomName,_this.careerLevel,_this.memberCount,const DeepCollectionEquality().hash(_this.positionCodes),_this.positionCustomName,_this.regionCode,_this.introduction,_this.creating,_this.failure,_this.created);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BandCreateState;
  return 'BandCreateState(name: ${_this.name}, nameCheck: ${_this.nameCheck}, checkingName: ${_this.checkingName}, nameCheckFailure: ${_this.nameCheckFailure}, genreCodes: ${_this.genreCodes}, genreCustomName: ${_this.genreCustomName}, careerLevel: ${_this.careerLevel}, memberCount: ${_this.memberCount}, positionCodes: ${_this.positionCodes}, positionCustomName: ${_this.positionCustomName}, regionCode: ${_this.regionCode}, introduction: ${_this.introduction}, creating: ${_this.creating}, failure: ${_this.failure}, created: ${_this.created})';
}


}

/// @nodoc
abstract mixin class $BandCreateStateCopyWith<$Res>  {
  factory $BandCreateStateCopyWith(BandCreateState value, $Res Function(BandCreateState) _then) = _$BandCreateStateCopyWithImpl;
@useResult
$Res call({
 String name, BandNameCheckResult? nameCheck, bool checkingName, BandFailureReason? nameCheckFailure, List<String> genreCodes, String genreCustomName, String? careerLevel, int memberCount, List<String> positionCodes, String positionCustomName, String? regionCode, String introduction, bool creating, BandFailureReason? failure, CreatedBand? created
});




}
/// @nodoc
class _$BandCreateStateCopyWithImpl<$Res>
    implements $BandCreateStateCopyWith<$Res> {
  _$BandCreateStateCopyWithImpl(this._self, this._then);

  final BandCreateState _self;
  final $Res Function(BandCreateState) _then;

/// Create a copy of BandCreateState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? nameCheck = freezed,Object? checkingName = null,Object? nameCheckFailure = freezed,Object? genreCodes = null,Object? genreCustomName = null,Object? careerLevel = freezed,Object? memberCount = null,Object? positionCodes = null,Object? positionCustomName = null,Object? regionCode = freezed,Object? introduction = null,Object? creating = null,Object? failure = freezed,Object? created = freezed,}) {
  return _then(BandCreateState(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,nameCheck: freezed == nameCheck ? _self.nameCheck : nameCheck // ignore: cast_nullable_to_non_nullable
as BandNameCheckResult?,checkingName: null == checkingName ? _self.checkingName : checkingName // ignore: cast_nullable_to_non_nullable
as bool,nameCheckFailure: freezed == nameCheckFailure ? _self.nameCheckFailure : nameCheckFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,genreCodes: null == genreCodes ? _self.genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: null == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,positionCodes: null == positionCodes ? _self.positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: null == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String,regionCode: freezed == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String?,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,creating: null == creating ? _self.creating : creating // ignore: cast_nullable_to_non_nullable
as bool,failure: freezed == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,created: freezed == created ? _self.created : created // ignore: cast_nullable_to_non_nullable
as CreatedBand?,
  ));
}

}


/// Adds pattern-matching-related methods to [BandCreateState].
extension BandCreateStatePatterns on BandCreateState {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandCreateState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandCreateState value)  $default,){
final _that = this;
switch (_that) {
case _BandCreateState():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandCreateState value)?  $default,){
final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  int memberCount,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  String introduction,  bool creating,  BandFailureReason? failure,  CreatedBand? created)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that.name,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.memberCount,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.introduction,_that.creating,_that.failure,_that.created);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  int memberCount,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  String introduction,  bool creating,  BandFailureReason? failure,  CreatedBand? created)  $default,) {final _that = this;
switch (_that) {
case _BandCreateState():
return $default(_that.name,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.memberCount,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.introduction,_that.creating,_that.failure,_that.created);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  int memberCount,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  String introduction,  bool creating,  BandFailureReason? failure,  CreatedBand? created)?  $default,) {final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that.name,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.memberCount,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.introduction,_that.creating,_that.failure,_that.created);case _:
  return null;

}
}

}

/// @nodoc


class _BandCreateState extends BandCreateState with DiagnosticableTreeMixin {
  const _BandCreateState({this.name = '', this.nameCheck, this.checkingName = false, this.nameCheckFailure,  List<String> genreCodes = const <String>[], this.genreCustomName = '', this.careerLevel, this.memberCount = memberCountMin,  List<String> positionCodes = const <String>[], this.positionCustomName = '', this.regionCode, this.introduction = '', this.creating = false, this.failure, this.created}): _genreCodes = genreCodes,_positionCodes = positionCodes,super._();
  

@override@JsonKey() final  String name;
/// [name]의 확인 결과. 형식 오류는 입력이 멈추면 검사기가,
/// 중복 여부는 "중복 확인" 버튼으로 서버가 정한다. 이름을 고치면 null.
@override final  BandNameCheckResult? nameCheck;
/// "중복 확인"으로 [name]을 서버에 묻는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
@override@JsonKey() final  bool checkingName;
/// "중복 확인"이 실패한 이유 (연결 실패 등). 화면은 입력칸 아래에 보이고, 버튼을 다시 누를 수 있다.
/// 생성 실패([failure])와 따로 둔다.
@override final  BandFailureReason? nameCheckFailure;
/// 고른 순서대로.
 final  List<String> _genreCodes;
/// 고른 순서대로.
@override@JsonKey() List<String> get genreCodes {
  if (_genreCodes is EqualUnmodifiableListView) return _genreCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genreCodes);
}

@override@JsonKey() final  String genreCustomName;
/// 하나만 고른다.
@override final  String? careerLevel;
@override@JsonKey() final  int memberCount;
/// 고른 순서대로.
 final  List<String> _positionCodes;
/// 고른 순서대로.
@override@JsonKey() List<String> get positionCodes {
  if (_positionCodes is EqualUnmodifiableListView) return _positionCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_positionCodes);
}

@override@JsonKey() final  String positionCustomName;
/// 시·도 하나.
@override final  String? regionCode;
/// 선택. 최대 200자.
@override@JsonKey() final  String introduction;
/// 만드는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
@override@JsonKey() final  bool creating;
/// 마지막 생성이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
@override final  BandFailureReason? failure;
/// 만든 밴드 (방 코드 포함). 화면은 이 값이 생기면 방 코드 안내로 넘어간다.
@override final  CreatedBand? created;

/// Create a copy of BandCreateState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandCreateStateCopyWith<_BandCreateState> get copyWith => __$BandCreateStateCopyWithImpl<_BandCreateState>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandCreateState'))
    ..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('nameCheck', nameCheck))..add(DiagnosticsProperty('checkingName', checkingName))..add(DiagnosticsProperty('nameCheckFailure', nameCheckFailure))..add(DiagnosticsProperty('genreCodes', genreCodes))..add(DiagnosticsProperty('genreCustomName', genreCustomName))..add(DiagnosticsProperty('careerLevel', careerLevel))..add(DiagnosticsProperty('memberCount', memberCount))..add(DiagnosticsProperty('positionCodes', positionCodes))..add(DiagnosticsProperty('positionCustomName', positionCustomName))..add(DiagnosticsProperty('regionCode', regionCode))..add(DiagnosticsProperty('introduction', introduction))..add(DiagnosticsProperty('creating', creating))..add(DiagnosticsProperty('failure', failure))..add(DiagnosticsProperty('created', created));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandCreateState&&(identical(other.name, name) || other.name == name)&&(identical(other.nameCheck, nameCheck) || other.nameCheck == nameCheck)&&(identical(other.checkingName, checkingName) || other.checkingName == checkingName)&&(identical(other.nameCheckFailure, nameCheckFailure) || other.nameCheckFailure == nameCheckFailure)&&const DeepCollectionEquality().equals(other.genreCodes, _genreCodes)&&(identical(other.genreCustomName, genreCustomName) || other.genreCustomName == genreCustomName)&&(identical(other.careerLevel, careerLevel) || other.careerLevel == careerLevel)&&(identical(other.memberCount, memberCount) || other.memberCount == memberCount)&&const DeepCollectionEquality().equals(other.positionCodes, _positionCodes)&&(identical(other.positionCustomName, positionCustomName) || other.positionCustomName == positionCustomName)&&(identical(other.regionCode, regionCode) || other.regionCode == regionCode)&&(identical(other.introduction, introduction) || other.introduction == introduction)&&(identical(other.creating, creating) || other.creating == creating)&&(identical(other.failure, failure) || other.failure == failure)&&(identical(other.created, created) || other.created == created));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,nameCheck,checkingName,nameCheckFailure,const DeepCollectionEquality().hash(_genreCodes),genreCustomName,careerLevel,memberCount,const DeepCollectionEquality().hash(_positionCodes),positionCustomName,regionCode,introduction,creating,failure,created);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandCreateState(name: $name, nameCheck: $nameCheck, checkingName: $checkingName, nameCheckFailure: $nameCheckFailure, genreCodes: $genreCodes, genreCustomName: $genreCustomName, careerLevel: $careerLevel, memberCount: $memberCount, positionCodes: $positionCodes, positionCustomName: $positionCustomName, regionCode: $regionCode, introduction: $introduction, creating: $creating, failure: $failure, created: $created)';
}


}

/// @nodoc
abstract mixin class _$BandCreateStateCopyWith<$Res> implements $BandCreateStateCopyWith<$Res> {
  factory _$BandCreateStateCopyWith(_BandCreateState value, $Res Function(_BandCreateState) _then) = __$BandCreateStateCopyWithImpl;
@override @useResult
$Res call({
 String name, BandNameCheckResult? nameCheck, bool checkingName, BandFailureReason? nameCheckFailure, List<String> genreCodes, String genreCustomName, String? careerLevel, int memberCount, List<String> positionCodes, String positionCustomName, String? regionCode, String introduction, bool creating, BandFailureReason? failure, CreatedBand? created
});




}
/// @nodoc
class __$BandCreateStateCopyWithImpl<$Res>
    implements _$BandCreateStateCopyWith<$Res> {
  __$BandCreateStateCopyWithImpl(this._self, this._then);

  final _BandCreateState _self;
  final $Res Function(_BandCreateState) _then;

/// Create a copy of BandCreateState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? nameCheck = freezed,Object? checkingName = null,Object? nameCheckFailure = freezed,Object? genreCodes = null,Object? genreCustomName = null,Object? careerLevel = freezed,Object? memberCount = null,Object? positionCodes = null,Object? positionCustomName = null,Object? regionCode = freezed,Object? introduction = null,Object? creating = null,Object? failure = freezed,Object? created = freezed,}) {
  return _then(_BandCreateState(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,nameCheck: freezed == nameCheck ? _self.nameCheck : nameCheck // ignore: cast_nullable_to_non_nullable
as BandNameCheckResult?,checkingName: null == checkingName ? _self.checkingName : checkingName // ignore: cast_nullable_to_non_nullable
as bool,nameCheckFailure: freezed == nameCheckFailure ? _self.nameCheckFailure : nameCheckFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,genreCodes: null == genreCodes ? _self._genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: null == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,memberCount: null == memberCount ? _self.memberCount : memberCount // ignore: cast_nullable_to_non_nullable
as int,positionCodes: null == positionCodes ? _self._positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: null == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String,regionCode: freezed == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String?,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,creating: null == creating ? _self.creating : creating // ignore: cast_nullable_to_non_nullable
as bool,failure: freezed == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,created: freezed == created ? _self.created : created // ignore: cast_nullable_to_non_nullable
as CreatedBand?,
  ));
}


}

// dart format on

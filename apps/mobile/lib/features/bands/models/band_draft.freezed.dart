// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_draft.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandDraft {

 String get name;/// 고른 순서대로. [genreCustomCode]가 있으면 [genreCustomName]을 보낸다.
 List<String> get genreCodes; String? get genreCustomName;/// 고른 순서대로. [positionCustomCode]가 있으면 [positionCustomName]을 보낸다.
 List<String> get positionCodes; String? get positionCustomName; String get careerLevel;/// 시·도 코드.
 String get regionCode;/// 고른 시·도의 시·군·구 코드. 시·도 전체는 ALL 하나로 담는다.
 List<String> get districtCodes;/// 밴드 소개. 생성 화면에서 비어 있는 값으로는 진행할 수 없다.
 String? get introduction;/// 업로드한 사진 주소. 건너뛰면 null (기본 이미지).
 String? get profileImageUrl;
/// Create a copy of BandDraft
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandDraftCopyWith<BandDraft> get copyWith => _$BandDraftCopyWithImpl<BandDraft>(this as BandDraft, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandDraft;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandDraft&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.genreCodes, _this.genreCodes)&&(identical(other.genreCustomName, _this.genreCustomName) || other.genreCustomName == _this.genreCustomName)&&const DeepCollectionEquality().equals(other.positionCodes, _this.positionCodes)&&(identical(other.positionCustomName, _this.positionCustomName) || other.positionCustomName == _this.positionCustomName)&&(identical(other.careerLevel, _this.careerLevel) || other.careerLevel == _this.careerLevel)&&(identical(other.regionCode, _this.regionCode) || other.regionCode == _this.regionCode)&&const DeepCollectionEquality().equals(other.districtCodes, _this.districtCodes)&&(identical(other.introduction, _this.introduction) || other.introduction == _this.introduction)&&(identical(other.profileImageUrl, _this.profileImageUrl) || other.profileImageUrl == _this.profileImageUrl));
}


@override
int get hashCode {
  final _this = this as BandDraft;
  return Object.hash(runtimeType,_this.name,const DeepCollectionEquality().hash(_this.genreCodes),_this.genreCustomName,const DeepCollectionEquality().hash(_this.positionCodes),_this.positionCustomName,_this.careerLevel,_this.regionCode,const DeepCollectionEquality().hash(_this.districtCodes),_this.introduction,_this.profileImageUrl);
}

@override
String toString() {
  final _this = this as BandDraft;
  return 'BandDraft(name: ${_this.name}, genreCodes: ${_this.genreCodes}, genreCustomName: ${_this.genreCustomName}, positionCodes: ${_this.positionCodes}, positionCustomName: ${_this.positionCustomName}, careerLevel: ${_this.careerLevel}, regionCode: ${_this.regionCode}, districtCodes: ${_this.districtCodes}, introduction: ${_this.introduction}, profileImageUrl: ${_this.profileImageUrl})';
}


}

/// @nodoc
abstract mixin class $BandDraftCopyWith<$Res>  {
  factory $BandDraftCopyWith(BandDraft value, $Res Function(BandDraft) _then) = _$BandDraftCopyWithImpl;
@useResult
$Res call({
 String name, List<String> genreCodes, String? genreCustomName, List<String> positionCodes, String? positionCustomName, String careerLevel, String regionCode, List<String> districtCodes, String? introduction, String? profileImageUrl
});




}
/// @nodoc
class _$BandDraftCopyWithImpl<$Res>
    implements $BandDraftCopyWith<$Res> {
  _$BandDraftCopyWithImpl(this._self, this._then);

  final BandDraft _self;
  final $Res Function(BandDraft) _then;

/// Create a copy of BandDraft
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? genreCodes = null,Object? genreCustomName = freezed,Object? positionCodes = null,Object? positionCustomName = freezed,Object? careerLevel = null,Object? regionCode = null,Object? districtCodes = null,Object? introduction = freezed,Object? profileImageUrl = freezed,}) {
  return _then(BandDraft(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,genreCodes: null == genreCodes ? _self.genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: freezed == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self.positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: freezed == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String?,careerLevel: null == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String,regionCode: null == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String,districtCodes: null == districtCodes ? _self.districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: freezed == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String?,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BandDraft].
extension BandDraftPatterns on BandDraft {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandDraft value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandDraft() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandDraft value)  $default,){
final _that = this;
switch (_that) {
case _BandDraft():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandDraft value)?  $default,){
final _that = this;
switch (_that) {
case _BandDraft() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String? introduction,  String? profileImageUrl)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandDraft() when $default != null:
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String? introduction,  String? profileImageUrl)  $default,) {final _that = this;
switch (_that) {
case _BandDraft():
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String? introduction,  String? profileImageUrl)?  $default,) {final _that = this;
switch (_that) {
case _BandDraft() when $default != null:
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl);case _:
  return null;

}
}

}

/// @nodoc


class _BandDraft implements BandDraft {
  const _BandDraft({required this.name, required  List<String> genreCodes, this.genreCustomName, required  List<String> positionCodes, this.positionCustomName, required this.careerLevel, required this.regionCode, required  List<String> districtCodes, this.introduction, this.profileImageUrl}): _genreCodes = genreCodes,_positionCodes = positionCodes,_districtCodes = districtCodes;
  

@override final  String name;
/// 고른 순서대로. [genreCustomCode]가 있으면 [genreCustomName]을 보낸다.
 final  List<String> _genreCodes;
/// 고른 순서대로. [genreCustomCode]가 있으면 [genreCustomName]을 보낸다.
@override List<String> get genreCodes {
  if (_genreCodes is EqualUnmodifiableListView) return _genreCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genreCodes);
}

@override final  String? genreCustomName;
/// 고른 순서대로. [positionCustomCode]가 있으면 [positionCustomName]을 보낸다.
 final  List<String> _positionCodes;
/// 고른 순서대로. [positionCustomCode]가 있으면 [positionCustomName]을 보낸다.
@override List<String> get positionCodes {
  if (_positionCodes is EqualUnmodifiableListView) return _positionCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_positionCodes);
}

@override final  String? positionCustomName;
@override final  String careerLevel;
/// 시·도 코드.
@override final  String regionCode;
/// 고른 시·도의 시·군·구 코드. 시·도 전체는 ALL 하나로 담는다.
 final  List<String> _districtCodes;
/// 고른 시·도의 시·군·구 코드. 시·도 전체는 ALL 하나로 담는다.
@override List<String> get districtCodes {
  if (_districtCodes is EqualUnmodifiableListView) return _districtCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_districtCodes);
}

/// 밴드 소개. 생성 화면에서 비어 있는 값으로는 진행할 수 없다.
@override final  String? introduction;
/// 업로드한 사진 주소. 건너뛰면 null (기본 이미지).
@override final  String? profileImageUrl;

/// Create a copy of BandDraft
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandDraftCopyWith<_BandDraft> get copyWith => __$BandDraftCopyWithImpl<_BandDraft>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandDraft&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.genreCodes, _genreCodes)&&(identical(other.genreCustomName, genreCustomName) || other.genreCustomName == genreCustomName)&&const DeepCollectionEquality().equals(other.positionCodes, _positionCodes)&&(identical(other.positionCustomName, positionCustomName) || other.positionCustomName == positionCustomName)&&(identical(other.careerLevel, careerLevel) || other.careerLevel == careerLevel)&&(identical(other.regionCode, regionCode) || other.regionCode == regionCode)&&const DeepCollectionEquality().equals(other.districtCodes, _districtCodes)&&(identical(other.introduction, introduction) || other.introduction == introduction)&&(identical(other.profileImageUrl, profileImageUrl) || other.profileImageUrl == profileImageUrl));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,const DeepCollectionEquality().hash(_genreCodes),genreCustomName,const DeepCollectionEquality().hash(_positionCodes),positionCustomName,careerLevel,regionCode,const DeepCollectionEquality().hash(_districtCodes),introduction,profileImageUrl);
}

@override
String toString() {
    return 'BandDraft(name: $name, genreCodes: $genreCodes, genreCustomName: $genreCustomName, positionCodes: $positionCodes, positionCustomName: $positionCustomName, careerLevel: $careerLevel, regionCode: $regionCode, districtCodes: $districtCodes, introduction: $introduction, profileImageUrl: $profileImageUrl)';
}


}

/// @nodoc
abstract mixin class _$BandDraftCopyWith<$Res> implements $BandDraftCopyWith<$Res> {
  factory _$BandDraftCopyWith(_BandDraft value, $Res Function(_BandDraft) _then) = __$BandDraftCopyWithImpl;
@override @useResult
$Res call({
 String name, List<String> genreCodes, String? genreCustomName, List<String> positionCodes, String? positionCustomName, String careerLevel, String regionCode, List<String> districtCodes, String? introduction, String? profileImageUrl
});




}
/// @nodoc
class __$BandDraftCopyWithImpl<$Res>
    implements _$BandDraftCopyWith<$Res> {
  __$BandDraftCopyWithImpl(this._self, this._then);

  final _BandDraft _self;
  final $Res Function(_BandDraft) _then;

/// Create a copy of BandDraft
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? genreCodes = null,Object? genreCustomName = freezed,Object? positionCodes = null,Object? positionCustomName = freezed,Object? careerLevel = null,Object? regionCode = null,Object? districtCodes = null,Object? introduction = freezed,Object? profileImageUrl = freezed,}) {
  return _then(_BandDraft(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,genreCodes: null == genreCodes ? _self._genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: freezed == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self._positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: freezed == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String?,careerLevel: null == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String,regionCode: null == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String,districtCodes: null == districtCodes ? _self._districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: freezed == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String?,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on

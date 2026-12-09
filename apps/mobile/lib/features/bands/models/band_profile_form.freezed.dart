// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_profile_form.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandProfileForm {

 String get name;/// 고른 순서대로. `BandDraft.genreCustomCode`가 있으면 [genreCustomName]을 보낸다.
 List<String> get genreCodes; String? get genreCustomName;/// 고른 순서대로. `BandDraft.positionCustomCode`가 있으면 [positionCustomName]을 보낸다.
 List<String> get positionCodes; String? get positionCustomName; String get careerLevel;/// 시·도 코드.
 String get regionCode;/// [regionCode]의 시·군·구 코드. 시·도 전체는 `ALL` 하나만 담는다.
 List<String> get districtCodes;/// 필수. 예전에 비워 둔 밴드면 빈 글자로 읽는다.
 String get introduction;/// 대표 사진 주소. 없으면 null(기본 이미지).
 String? get profileImageUrl;/// 입력한 주소 그대로. 칩 글자는 프로필 화면이 주소에서 만든다.
 List<String> get snsUrls;/// 올린 사진 주소 (표시 순서).
 List<String> get photoUrls;/// 영상 링크. 수정 화면(Figma 1372:21851)에 자리가 없어 고치지 않고 그대로 보낸다.
 List<String> get videoUrls;
/// Create a copy of BandProfileForm
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandProfileFormCopyWith<BandProfileForm> get copyWith => _$BandProfileFormCopyWithImpl<BandProfileForm>(this as BandProfileForm, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandProfileForm;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandProfileForm&&(identical(other.name, _this.name) || other.name == _this.name)&&const DeepCollectionEquality().equals(other.genreCodes, _this.genreCodes)&&(identical(other.genreCustomName, _this.genreCustomName) || other.genreCustomName == _this.genreCustomName)&&const DeepCollectionEquality().equals(other.positionCodes, _this.positionCodes)&&(identical(other.positionCustomName, _this.positionCustomName) || other.positionCustomName == _this.positionCustomName)&&(identical(other.careerLevel, _this.careerLevel) || other.careerLevel == _this.careerLevel)&&(identical(other.regionCode, _this.regionCode) || other.regionCode == _this.regionCode)&&const DeepCollectionEquality().equals(other.districtCodes, _this.districtCodes)&&(identical(other.introduction, _this.introduction) || other.introduction == _this.introduction)&&(identical(other.profileImageUrl, _this.profileImageUrl) || other.profileImageUrl == _this.profileImageUrl)&&const DeepCollectionEquality().equals(other.snsUrls, _this.snsUrls)&&const DeepCollectionEquality().equals(other.photoUrls, _this.photoUrls)&&const DeepCollectionEquality().equals(other.videoUrls, _this.videoUrls));
}


@override
int get hashCode {
  final _this = this as BandProfileForm;
  return Object.hash(runtimeType,_this.name,const DeepCollectionEquality().hash(_this.genreCodes),_this.genreCustomName,const DeepCollectionEquality().hash(_this.positionCodes),_this.positionCustomName,_this.careerLevel,_this.regionCode,const DeepCollectionEquality().hash(_this.districtCodes),_this.introduction,_this.profileImageUrl,const DeepCollectionEquality().hash(_this.snsUrls),const DeepCollectionEquality().hash(_this.photoUrls),const DeepCollectionEquality().hash(_this.videoUrls));
}

@override
String toString() {
  final _this = this as BandProfileForm;
  return 'BandProfileForm(name: ${_this.name}, genreCodes: ${_this.genreCodes}, genreCustomName: ${_this.genreCustomName}, positionCodes: ${_this.positionCodes}, positionCustomName: ${_this.positionCustomName}, careerLevel: ${_this.careerLevel}, regionCode: ${_this.regionCode}, districtCodes: ${_this.districtCodes}, introduction: ${_this.introduction}, profileImageUrl: ${_this.profileImageUrl}, snsUrls: ${_this.snsUrls}, photoUrls: ${_this.photoUrls}, videoUrls: ${_this.videoUrls})';
}


}

/// @nodoc
abstract mixin class $BandProfileFormCopyWith<$Res>  {
  factory $BandProfileFormCopyWith(BandProfileForm value, $Res Function(BandProfileForm) _then) = _$BandProfileFormCopyWithImpl;
@useResult
$Res call({
 String name, List<String> genreCodes, String? genreCustomName, List<String> positionCodes, String? positionCustomName, String careerLevel, String regionCode, List<String> districtCodes, String introduction, String? profileImageUrl, List<String> snsUrls, List<String> photoUrls, List<String> videoUrls
});




}
/// @nodoc
class _$BandProfileFormCopyWithImpl<$Res>
    implements $BandProfileFormCopyWith<$Res> {
  _$BandProfileFormCopyWithImpl(this._self, this._then);

  final BandProfileForm _self;
  final $Res Function(BandProfileForm) _then;

/// Create a copy of BandProfileForm
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? genreCodes = null,Object? genreCustomName = freezed,Object? positionCodes = null,Object? positionCustomName = freezed,Object? careerLevel = null,Object? regionCode = null,Object? districtCodes = null,Object? introduction = null,Object? profileImageUrl = freezed,Object? snsUrls = null,Object? photoUrls = null,Object? videoUrls = null,}) {
  return _then(BandProfileForm(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,genreCodes: null == genreCodes ? _self.genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: freezed == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self.positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: freezed == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String?,careerLevel: null == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String,regionCode: null == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String,districtCodes: null == districtCodes ? _self.districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,snsUrls: null == snsUrls ? _self.snsUrls : snsUrls // ignore: cast_nullable_to_non_nullable
as List<String>,photoUrls: null == photoUrls ? _self.photoUrls : photoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,videoUrls: null == videoUrls ? _self.videoUrls : videoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [BandProfileForm].
extension BandProfileFormPatterns on BandProfileForm {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandProfileForm value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandProfileForm() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandProfileForm value)  $default,){
final _that = this;
switch (_that) {
case _BandProfileForm():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandProfileForm value)?  $default,){
final _that = this;
switch (_that) {
case _BandProfileForm() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String introduction,  String? profileImageUrl,  List<String> snsUrls,  List<String> photoUrls,  List<String> videoUrls)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandProfileForm() when $default != null:
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl,_that.snsUrls,_that.photoUrls,_that.videoUrls);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String introduction,  String? profileImageUrl,  List<String> snsUrls,  List<String> photoUrls,  List<String> videoUrls)  $default,) {final _that = this;
switch (_that) {
case _BandProfileForm():
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl,_that.snsUrls,_that.photoUrls,_that.videoUrls);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  List<String> genreCodes,  String? genreCustomName,  List<String> positionCodes,  String? positionCustomName,  String careerLevel,  String regionCode,  List<String> districtCodes,  String introduction,  String? profileImageUrl,  List<String> snsUrls,  List<String> photoUrls,  List<String> videoUrls)?  $default,) {final _that = this;
switch (_that) {
case _BandProfileForm() when $default != null:
return $default(_that.name,_that.genreCodes,_that.genreCustomName,_that.positionCodes,_that.positionCustomName,_that.careerLevel,_that.regionCode,_that.districtCodes,_that.introduction,_that.profileImageUrl,_that.snsUrls,_that.photoUrls,_that.videoUrls);case _:
  return null;

}
}

}

/// @nodoc


class _BandProfileForm implements BandProfileForm {
  const _BandProfileForm({required this.name, required  List<String> genreCodes, this.genreCustomName, required  List<String> positionCodes, this.positionCustomName, required this.careerLevel, required this.regionCode, required  List<String> districtCodes, this.introduction = '', this.profileImageUrl,  List<String> snsUrls = const <String>[],  List<String> photoUrls = const <String>[],  List<String> videoUrls = const <String>[]}): _genreCodes = genreCodes,_positionCodes = positionCodes,_districtCodes = districtCodes,_snsUrls = snsUrls,_photoUrls = photoUrls,_videoUrls = videoUrls;
  

@override final  String name;
/// 고른 순서대로. `BandDraft.genreCustomCode`가 있으면 [genreCustomName]을 보낸다.
 final  List<String> _genreCodes;
/// 고른 순서대로. `BandDraft.genreCustomCode`가 있으면 [genreCustomName]을 보낸다.
@override List<String> get genreCodes {
  if (_genreCodes is EqualUnmodifiableListView) return _genreCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genreCodes);
}

@override final  String? genreCustomName;
/// 고른 순서대로. `BandDraft.positionCustomCode`가 있으면 [positionCustomName]을 보낸다.
 final  List<String> _positionCodes;
/// 고른 순서대로. `BandDraft.positionCustomCode`가 있으면 [positionCustomName]을 보낸다.
@override List<String> get positionCodes {
  if (_positionCodes is EqualUnmodifiableListView) return _positionCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_positionCodes);
}

@override final  String? positionCustomName;
@override final  String careerLevel;
/// 시·도 코드.
@override final  String regionCode;
/// [regionCode]의 시·군·구 코드. 시·도 전체는 `ALL` 하나만 담는다.
 final  List<String> _districtCodes;
/// [regionCode]의 시·군·구 코드. 시·도 전체는 `ALL` 하나만 담는다.
@override List<String> get districtCodes {
  if (_districtCodes is EqualUnmodifiableListView) return _districtCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_districtCodes);
}

/// 필수. 예전에 비워 둔 밴드면 빈 글자로 읽는다.
@override@JsonKey() final  String introduction;
/// 대표 사진 주소. 없으면 null(기본 이미지).
@override final  String? profileImageUrl;
/// 입력한 주소 그대로. 칩 글자는 프로필 화면이 주소에서 만든다.
 final  List<String> _snsUrls;
/// 입력한 주소 그대로. 칩 글자는 프로필 화면이 주소에서 만든다.
@override@JsonKey() List<String> get snsUrls {
  if (_snsUrls is EqualUnmodifiableListView) return _snsUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_snsUrls);
}

/// 올린 사진 주소 (표시 순서).
 final  List<String> _photoUrls;
/// 올린 사진 주소 (표시 순서).
@override@JsonKey() List<String> get photoUrls {
  if (_photoUrls is EqualUnmodifiableListView) return _photoUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_photoUrls);
}

/// 영상 링크. 수정 화면(Figma 1372:21851)에 자리가 없어 고치지 않고 그대로 보낸다.
 final  List<String> _videoUrls;
/// 영상 링크. 수정 화면(Figma 1372:21851)에 자리가 없어 고치지 않고 그대로 보낸다.
@override@JsonKey() List<String> get videoUrls {
  if (_videoUrls is EqualUnmodifiableListView) return _videoUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_videoUrls);
}


/// Create a copy of BandProfileForm
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandProfileFormCopyWith<_BandProfileForm> get copyWith => __$BandProfileFormCopyWithImpl<_BandProfileForm>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandProfileForm&&(identical(other.name, name) || other.name == name)&&const DeepCollectionEquality().equals(other.genreCodes, _genreCodes)&&(identical(other.genreCustomName, genreCustomName) || other.genreCustomName == genreCustomName)&&const DeepCollectionEquality().equals(other.positionCodes, _positionCodes)&&(identical(other.positionCustomName, positionCustomName) || other.positionCustomName == positionCustomName)&&(identical(other.careerLevel, careerLevel) || other.careerLevel == careerLevel)&&(identical(other.regionCode, regionCode) || other.regionCode == regionCode)&&const DeepCollectionEquality().equals(other.districtCodes, _districtCodes)&&(identical(other.introduction, introduction) || other.introduction == introduction)&&(identical(other.profileImageUrl, profileImageUrl) || other.profileImageUrl == profileImageUrl)&&const DeepCollectionEquality().equals(other.snsUrls, _snsUrls)&&const DeepCollectionEquality().equals(other.photoUrls, _photoUrls)&&const DeepCollectionEquality().equals(other.videoUrls, _videoUrls));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,const DeepCollectionEquality().hash(_genreCodes),genreCustomName,const DeepCollectionEquality().hash(_positionCodes),positionCustomName,careerLevel,regionCode,const DeepCollectionEquality().hash(_districtCodes),introduction,profileImageUrl,const DeepCollectionEquality().hash(_snsUrls),const DeepCollectionEquality().hash(_photoUrls),const DeepCollectionEquality().hash(_videoUrls));
}

@override
String toString() {
    return 'BandProfileForm(name: $name, genreCodes: $genreCodes, genreCustomName: $genreCustomName, positionCodes: $positionCodes, positionCustomName: $positionCustomName, careerLevel: $careerLevel, regionCode: $regionCode, districtCodes: $districtCodes, introduction: $introduction, profileImageUrl: $profileImageUrl, snsUrls: $snsUrls, photoUrls: $photoUrls, videoUrls: $videoUrls)';
}


}

/// @nodoc
abstract mixin class _$BandProfileFormCopyWith<$Res> implements $BandProfileFormCopyWith<$Res> {
  factory _$BandProfileFormCopyWith(_BandProfileForm value, $Res Function(_BandProfileForm) _then) = __$BandProfileFormCopyWithImpl;
@override @useResult
$Res call({
 String name, List<String> genreCodes, String? genreCustomName, List<String> positionCodes, String? positionCustomName, String careerLevel, String regionCode, List<String> districtCodes, String introduction, String? profileImageUrl, List<String> snsUrls, List<String> photoUrls, List<String> videoUrls
});




}
/// @nodoc
class __$BandProfileFormCopyWithImpl<$Res>
    implements _$BandProfileFormCopyWith<$Res> {
  __$BandProfileFormCopyWithImpl(this._self, this._then);

  final _BandProfileForm _self;
  final $Res Function(_BandProfileForm) _then;

/// Create a copy of BandProfileForm
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? genreCodes = null,Object? genreCustomName = freezed,Object? positionCodes = null,Object? positionCustomName = freezed,Object? careerLevel = null,Object? regionCode = null,Object? districtCodes = null,Object? introduction = null,Object? profileImageUrl = freezed,Object? snsUrls = null,Object? photoUrls = null,Object? videoUrls = null,}) {
  return _then(_BandProfileForm(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,genreCodes: null == genreCodes ? _self._genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: freezed == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self._positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: freezed == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String?,careerLevel: null == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String,regionCode: null == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String,districtCodes: null == districtCodes ? _self._districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,snsUrls: null == snsUrls ? _self._snsUrls : snsUrls // ignore: cast_nullable_to_non_nullable
as List<String>,photoUrls: null == photoUrls ? _self._photoUrls : photoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,videoUrls: null == videoUrls ? _self._videoUrls : videoUrls // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on

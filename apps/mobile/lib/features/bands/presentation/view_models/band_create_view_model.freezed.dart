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

 String get name;/// 입력이 멈춘 뒤 표시할 이름 형식 오류.
 BandNameProblem? get nameProblem;/// 고른 순서대로.
 List<String> get genreCodes; String get genreCustomName;/// 하나만 고른다.
 String? get careerLevel;/// 고른 순서대로.
 List<String> get positionCodes; String get positionCustomName;/// 시·도 하나.
 String? get regionCode; AsyncValue<List<BandOption>> get districtOptions;/// 시·군·구를 고른 순서. 시·도 전체는 ALL 하나만 담는다.
 List<String> get districtCodes;/// 필수. 최대 200자.
 String get introduction;/// 고른 대표 사진. 없으면 기본 이미지로 만든다.
 PickedPhoto? get photo;/// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
 bool get pickingPhoto;/// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
 PhotoPickProblem? get photoProblem;/// 만드는 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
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
    ..add(DiagnosticsProperty('name', _this.name))..add(DiagnosticsProperty('nameProblem', _this.nameProblem))..add(DiagnosticsProperty('genreCodes', _this.genreCodes))..add(DiagnosticsProperty('genreCustomName', _this.genreCustomName))..add(DiagnosticsProperty('careerLevel', _this.careerLevel))..add(DiagnosticsProperty('positionCodes', _this.positionCodes))..add(DiagnosticsProperty('positionCustomName', _this.positionCustomName))..add(DiagnosticsProperty('regionCode', _this.regionCode))..add(DiagnosticsProperty('districtOptions', _this.districtOptions))..add(DiagnosticsProperty('districtCodes', _this.districtCodes))..add(DiagnosticsProperty('introduction', _this.introduction))..add(DiagnosticsProperty('photo', _this.photo))..add(DiagnosticsProperty('pickingPhoto', _this.pickingPhoto))..add(DiagnosticsProperty('photoProblem', _this.photoProblem))..add(DiagnosticsProperty('creating', _this.creating))..add(DiagnosticsProperty('failure', _this.failure))..add(DiagnosticsProperty('created', _this.created));
}

@override
bool operator ==(Object other) {
  final _this = this as BandCreateState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandCreateState&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.nameProblem, _this.nameProblem) || other.nameProblem == _this.nameProblem)&&const DeepCollectionEquality().equals(other.genreCodes, _this.genreCodes)&&(identical(other.genreCustomName, _this.genreCustomName) || other.genreCustomName == _this.genreCustomName)&&(identical(other.careerLevel, _this.careerLevel) || other.careerLevel == _this.careerLevel)&&const DeepCollectionEquality().equals(other.positionCodes, _this.positionCodes)&&(identical(other.positionCustomName, _this.positionCustomName) || other.positionCustomName == _this.positionCustomName)&&(identical(other.regionCode, _this.regionCode) || other.regionCode == _this.regionCode)&&(identical(other.districtOptions, _this.districtOptions) || other.districtOptions == _this.districtOptions)&&const DeepCollectionEquality().equals(other.districtCodes, _this.districtCodes)&&(identical(other.introduction, _this.introduction) || other.introduction == _this.introduction)&&(identical(other.photo, _this.photo) || other.photo == _this.photo)&&(identical(other.pickingPhoto, _this.pickingPhoto) || other.pickingPhoto == _this.pickingPhoto)&&(identical(other.photoProblem, _this.photoProblem) || other.photoProblem == _this.photoProblem)&&(identical(other.creating, _this.creating) || other.creating == _this.creating)&&(identical(other.failure, _this.failure) || other.failure == _this.failure)&&(identical(other.created, _this.created) || other.created == _this.created));
}


@override
int get hashCode {
  final _this = this as BandCreateState;
  return Object.hash(runtimeType,_this.name,_this.nameProblem,const DeepCollectionEquality().hash(_this.genreCodes),_this.genreCustomName,_this.careerLevel,const DeepCollectionEquality().hash(_this.positionCodes),_this.positionCustomName,_this.regionCode,_this.districtOptions,const DeepCollectionEquality().hash(_this.districtCodes),_this.introduction,_this.photo,_this.pickingPhoto,_this.photoProblem,_this.creating,_this.failure,_this.created);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BandCreateState;
  return 'BandCreateState(name: ${_this.name}, nameProblem: ${_this.nameProblem}, genreCodes: ${_this.genreCodes}, genreCustomName: ${_this.genreCustomName}, careerLevel: ${_this.careerLevel}, positionCodes: ${_this.positionCodes}, positionCustomName: ${_this.positionCustomName}, regionCode: ${_this.regionCode}, districtOptions: ${_this.districtOptions}, districtCodes: ${_this.districtCodes}, introduction: ${_this.introduction}, photo: ${_this.photo}, pickingPhoto: ${_this.pickingPhoto}, photoProblem: ${_this.photoProblem}, creating: ${_this.creating}, failure: ${_this.failure}, created: ${_this.created})';
}


}

/// @nodoc
abstract mixin class $BandCreateStateCopyWith<$Res>  {
  factory $BandCreateStateCopyWith(BandCreateState value, $Res Function(BandCreateState) _then) = _$BandCreateStateCopyWithImpl;
@useResult
$Res call({
 String name, BandNameProblem? nameProblem, List<String> genreCodes, String genreCustomName, String? careerLevel, List<String> positionCodes, String positionCustomName, String? regionCode, AsyncValue<List<BandOption>> districtOptions, List<String> districtCodes, String introduction, PickedPhoto? photo, bool pickingPhoto, PhotoPickProblem? photoProblem, bool creating, BandFailureReason? failure, CreatedBand? created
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
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? nameProblem = freezed,Object? genreCodes = null,Object? genreCustomName = null,Object? careerLevel = freezed,Object? positionCodes = null,Object? positionCustomName = null,Object? regionCode = freezed,Object? districtOptions = null,Object? districtCodes = null,Object? introduction = null,Object? photo = freezed,Object? pickingPhoto = null,Object? photoProblem = freezed,Object? creating = null,Object? failure = freezed,Object? created = freezed,}) {
  return _then(BandCreateState(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,nameProblem: freezed == nameProblem ? _self.nameProblem : nameProblem // ignore: cast_nullable_to_non_nullable
as BandNameProblem?,genreCodes: null == genreCodes ? _self.genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: null == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self.positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: null == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String,regionCode: freezed == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String?,districtOptions: null == districtOptions ? _self.districtOptions : districtOptions // ignore: cast_nullable_to_non_nullable
as AsyncValue<List<BandOption>>,districtCodes: null == districtCodes ? _self.districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,photo: freezed == photo ? _self.photo : photo // ignore: cast_nullable_to_non_nullable
as PickedPhoto?,pickingPhoto: null == pickingPhoto ? _self.pickingPhoto : pickingPhoto // ignore: cast_nullable_to_non_nullable
as bool,photoProblem: freezed == photoProblem ? _self.photoProblem : photoProblem // ignore: cast_nullable_to_non_nullable
as PhotoPickProblem?,creating: null == creating ? _self.creating : creating // ignore: cast_nullable_to_non_nullable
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  BandNameProblem? nameProblem,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  AsyncValue<List<BandOption>> districtOptions,  List<String> districtCodes,  String introduction,  PickedPhoto? photo,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool creating,  BandFailureReason? failure,  CreatedBand? created)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that.name,_that.nameProblem,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.districtOptions,_that.districtCodes,_that.introduction,_that.photo,_that.pickingPhoto,_that.photoProblem,_that.creating,_that.failure,_that.created);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  BandNameProblem? nameProblem,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  AsyncValue<List<BandOption>> districtOptions,  List<String> districtCodes,  String introduction,  PickedPhoto? photo,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool creating,  BandFailureReason? failure,  CreatedBand? created)  $default,) {final _that = this;
switch (_that) {
case _BandCreateState():
return $default(_that.name,_that.nameProblem,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.districtOptions,_that.districtCodes,_that.introduction,_that.photo,_that.pickingPhoto,_that.photoProblem,_that.creating,_that.failure,_that.created);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  BandNameProblem? nameProblem,  List<String> genreCodes,  String genreCustomName,  String? careerLevel,  List<String> positionCodes,  String positionCustomName,  String? regionCode,  AsyncValue<List<BandOption>> districtOptions,  List<String> districtCodes,  String introduction,  PickedPhoto? photo,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool creating,  BandFailureReason? failure,  CreatedBand? created)?  $default,) {final _that = this;
switch (_that) {
case _BandCreateState() when $default != null:
return $default(_that.name,_that.nameProblem,_that.genreCodes,_that.genreCustomName,_that.careerLevel,_that.positionCodes,_that.positionCustomName,_that.regionCode,_that.districtOptions,_that.districtCodes,_that.introduction,_that.photo,_that.pickingPhoto,_that.photoProblem,_that.creating,_that.failure,_that.created);case _:
  return null;

}
}

}

/// @nodoc


class _BandCreateState extends BandCreateState with DiagnosticableTreeMixin {
  const _BandCreateState({this.name = '', this.nameProblem,  List<String> genreCodes = const <String>[], this.genreCustomName = '', this.careerLevel,  List<String> positionCodes = const <String>[], this.positionCustomName = '', this.regionCode, this.districtOptions = const AsyncData<List<BandOption>>([]),  List<String> districtCodes = const <String>[], this.introduction = '', this.photo, this.pickingPhoto = false, this.photoProblem, this.creating = false, this.failure, this.created}): _genreCodes = genreCodes,_positionCodes = positionCodes,_districtCodes = districtCodes,super._();
  

@override@JsonKey() final  String name;
/// 입력이 멈춘 뒤 표시할 이름 형식 오류.
@override final  BandNameProblem? nameProblem;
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
@override@JsonKey() final  AsyncValue<List<BandOption>> districtOptions;
/// 시·군·구를 고른 순서. 시·도 전체는 ALL 하나만 담는다.
 final  List<String> _districtCodes;
/// 시·군·구를 고른 순서. 시·도 전체는 ALL 하나만 담는다.
@override@JsonKey() List<String> get districtCodes {
  if (_districtCodes is EqualUnmodifiableListView) return _districtCodes;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_districtCodes);
}

/// 필수. 최대 200자.
@override@JsonKey() final  String introduction;
/// 고른 대표 사진. 없으면 기본 이미지로 만든다.
@override final  PickedPhoto? photo;
/// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
@override@JsonKey() final  bool pickingPhoto;
/// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
@override final  PhotoPickProblem? photoProblem;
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
    ..add(DiagnosticsProperty('name', name))..add(DiagnosticsProperty('nameProblem', nameProblem))..add(DiagnosticsProperty('genreCodes', genreCodes))..add(DiagnosticsProperty('genreCustomName', genreCustomName))..add(DiagnosticsProperty('careerLevel', careerLevel))..add(DiagnosticsProperty('positionCodes', positionCodes))..add(DiagnosticsProperty('positionCustomName', positionCustomName))..add(DiagnosticsProperty('regionCode', regionCode))..add(DiagnosticsProperty('districtOptions', districtOptions))..add(DiagnosticsProperty('districtCodes', districtCodes))..add(DiagnosticsProperty('introduction', introduction))..add(DiagnosticsProperty('photo', photo))..add(DiagnosticsProperty('pickingPhoto', pickingPhoto))..add(DiagnosticsProperty('photoProblem', photoProblem))..add(DiagnosticsProperty('creating', creating))..add(DiagnosticsProperty('failure', failure))..add(DiagnosticsProperty('created', created));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandCreateState&&(identical(other.name, name) || other.name == name)&&(identical(other.nameProblem, nameProblem) || other.nameProblem == nameProblem)&&const DeepCollectionEquality().equals(other.genreCodes, _genreCodes)&&(identical(other.genreCustomName, genreCustomName) || other.genreCustomName == genreCustomName)&&(identical(other.careerLevel, careerLevel) || other.careerLevel == careerLevel)&&const DeepCollectionEquality().equals(other.positionCodes, _positionCodes)&&(identical(other.positionCustomName, positionCustomName) || other.positionCustomName == positionCustomName)&&(identical(other.regionCode, regionCode) || other.regionCode == regionCode)&&(identical(other.districtOptions, districtOptions) || other.districtOptions == districtOptions)&&const DeepCollectionEquality().equals(other.districtCodes, _districtCodes)&&(identical(other.introduction, introduction) || other.introduction == introduction)&&(identical(other.photo, photo) || other.photo == photo)&&(identical(other.pickingPhoto, pickingPhoto) || other.pickingPhoto == pickingPhoto)&&(identical(other.photoProblem, photoProblem) || other.photoProblem == photoProblem)&&(identical(other.creating, creating) || other.creating == creating)&&(identical(other.failure, failure) || other.failure == failure)&&(identical(other.created, created) || other.created == created));
}


@override
int get hashCode {
    return Object.hash(runtimeType,name,nameProblem,const DeepCollectionEquality().hash(_genreCodes),genreCustomName,careerLevel,const DeepCollectionEquality().hash(_positionCodes),positionCustomName,regionCode,districtOptions,const DeepCollectionEquality().hash(_districtCodes),introduction,photo,pickingPhoto,photoProblem,creating,failure,created);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandCreateState(name: $name, nameProblem: $nameProblem, genreCodes: $genreCodes, genreCustomName: $genreCustomName, careerLevel: $careerLevel, positionCodes: $positionCodes, positionCustomName: $positionCustomName, regionCode: $regionCode, districtOptions: $districtOptions, districtCodes: $districtCodes, introduction: $introduction, photo: $photo, pickingPhoto: $pickingPhoto, photoProblem: $photoProblem, creating: $creating, failure: $failure, created: $created)';
}


}

/// @nodoc
abstract mixin class _$BandCreateStateCopyWith<$Res> implements $BandCreateStateCopyWith<$Res> {
  factory _$BandCreateStateCopyWith(_BandCreateState value, $Res Function(_BandCreateState) _then) = __$BandCreateStateCopyWithImpl;
@override @useResult
$Res call({
 String name, BandNameProblem? nameProblem, List<String> genreCodes, String genreCustomName, String? careerLevel, List<String> positionCodes, String positionCustomName, String? regionCode, AsyncValue<List<BandOption>> districtOptions, List<String> districtCodes, String introduction, PickedPhoto? photo, bool pickingPhoto, PhotoPickProblem? photoProblem, bool creating, BandFailureReason? failure, CreatedBand? created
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
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? nameProblem = freezed,Object? genreCodes = null,Object? genreCustomName = null,Object? careerLevel = freezed,Object? positionCodes = null,Object? positionCustomName = null,Object? regionCode = freezed,Object? districtOptions = null,Object? districtCodes = null,Object? introduction = null,Object? photo = freezed,Object? pickingPhoto = null,Object? photoProblem = freezed,Object? creating = null,Object? failure = freezed,Object? created = freezed,}) {
  return _then(_BandCreateState(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,nameProblem: freezed == nameProblem ? _self.nameProblem : nameProblem // ignore: cast_nullable_to_non_nullable
as BandNameProblem?,genreCodes: null == genreCodes ? _self._genreCodes : genreCodes // ignore: cast_nullable_to_non_nullable
as List<String>,genreCustomName: null == genreCustomName ? _self.genreCustomName : genreCustomName // ignore: cast_nullable_to_non_nullable
as String,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,positionCodes: null == positionCodes ? _self._positionCodes : positionCodes // ignore: cast_nullable_to_non_nullable
as List<String>,positionCustomName: null == positionCustomName ? _self.positionCustomName : positionCustomName // ignore: cast_nullable_to_non_nullable
as String,regionCode: freezed == regionCode ? _self.regionCode : regionCode // ignore: cast_nullable_to_non_nullable
as String?,districtOptions: null == districtOptions ? _self.districtOptions : districtOptions // ignore: cast_nullable_to_non_nullable
as AsyncValue<List<BandOption>>,districtCodes: null == districtCodes ? _self._districtCodes : districtCodes // ignore: cast_nullable_to_non_nullable
as List<String>,introduction: null == introduction ? _self.introduction : introduction // ignore: cast_nullable_to_non_nullable
as String,photo: freezed == photo ? _self.photo : photo // ignore: cast_nullable_to_non_nullable
as PickedPhoto?,pickingPhoto: null == pickingPhoto ? _self.pickingPhoto : pickingPhoto // ignore: cast_nullable_to_non_nullable
as bool,photoProblem: freezed == photoProblem ? _self.photoProblem : photoProblem // ignore: cast_nullable_to_non_nullable
as PhotoPickProblem?,creating: null == creating ? _self.creating : creating // ignore: cast_nullable_to_non_nullable
as bool,failure: freezed == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,created: freezed == created ? _self.created : created // ignore: cast_nullable_to_non_nullable
as CreatedBand?,
  ));
}


}

// dart format on

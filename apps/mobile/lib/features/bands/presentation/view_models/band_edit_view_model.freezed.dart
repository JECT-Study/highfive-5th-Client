// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_edit_view_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandEditPhoto implements DiagnosticableTreeMixin {




@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandEditPhoto'))
    ;
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BandEditPhoto);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandEditPhoto()';
}


}

/// @nodoc
class $BandEditPhotoCopyWith<$Res>  {
$BandEditPhotoCopyWith(BandEditPhoto _, $Res Function(BandEditPhoto) __);
}


/// Adds pattern-matching-related methods to [BandEditPhoto].
extension BandEditPhotoPatterns on BandEditPhoto {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( SavedBandEditPhoto value)?  saved,TResult Function( PickedBandEditPhoto value)?  picked,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SavedBandEditPhoto() when saved != null:
return saved(_that);case PickedBandEditPhoto() when picked != null:
return picked(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( SavedBandEditPhoto value)  saved,required TResult Function( PickedBandEditPhoto value)  picked,}){
final _that = this;
switch (_that) {
case SavedBandEditPhoto():
return saved(_that);case PickedBandEditPhoto():
return picked(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( SavedBandEditPhoto value)?  saved,TResult? Function( PickedBandEditPhoto value)?  picked,}){
final _that = this;
switch (_that) {
case SavedBandEditPhoto() when saved != null:
return saved(_that);case PickedBandEditPhoto() when picked != null:
return picked(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String url)?  saved,TResult Function( PickedPhoto photo)?  picked,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SavedBandEditPhoto() when saved != null:
return saved(_that.url);case PickedBandEditPhoto() when picked != null:
return picked(_that.photo);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String url)  saved,required TResult Function( PickedPhoto photo)  picked,}) {final _that = this;
switch (_that) {
case SavedBandEditPhoto():
return saved(_that.url);case PickedBandEditPhoto():
return picked(_that.photo);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String url)?  saved,TResult? Function( PickedPhoto photo)?  picked,}) {final _that = this;
switch (_that) {
case SavedBandEditPhoto() when saved != null:
return saved(_that.url);case PickedBandEditPhoto() when picked != null:
return picked(_that.photo);case _:
  return null;

}
}

}

/// @nodoc


class SavedBandEditPhoto with DiagnosticableTreeMixin implements BandEditPhoto {
  const SavedBandEditPhoto(this.url);
  

 final  String url;

/// Create a copy of BandEditPhoto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SavedBandEditPhotoCopyWith<SavedBandEditPhoto> get copyWith => _$SavedBandEditPhotoCopyWithImpl<SavedBandEditPhoto>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandEditPhoto.saved'))
    ..add(DiagnosticsProperty('url', url));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SavedBandEditPhoto&&(identical(other.url, url) || other.url == url));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandEditPhoto.saved(url: $url)';
}


}

/// @nodoc
abstract mixin class $SavedBandEditPhotoCopyWith<$Res> implements $BandEditPhotoCopyWith<$Res> {
  factory $SavedBandEditPhotoCopyWith(SavedBandEditPhoto value, $Res Function(SavedBandEditPhoto) _then) = _$SavedBandEditPhotoCopyWithImpl;
@useResult
$Res call({
 String url
});




}
/// @nodoc
class _$SavedBandEditPhotoCopyWithImpl<$Res>
    implements $SavedBandEditPhotoCopyWith<$Res> {
  _$SavedBandEditPhotoCopyWithImpl(this._self, this._then);

  final SavedBandEditPhoto _self;
  final $Res Function(SavedBandEditPhoto) _then;

/// Create a copy of BandEditPhoto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? url = null,}) {
  return _then(SavedBandEditPhoto(
null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class PickedBandEditPhoto with DiagnosticableTreeMixin implements BandEditPhoto {
  const PickedBandEditPhoto(this.photo);
  

 final  PickedPhoto photo;

/// Create a copy of BandEditPhoto
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PickedBandEditPhotoCopyWith<PickedBandEditPhoto> get copyWith => _$PickedBandEditPhotoCopyWithImpl<PickedBandEditPhoto>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandEditPhoto.picked'))
    ..add(DiagnosticsProperty('photo', photo));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is PickedBandEditPhoto&&(identical(other.photo, photo) || other.photo == photo));
}


@override
int get hashCode {
    return Object.hash(runtimeType,photo);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandEditPhoto.picked(photo: $photo)';
}


}

/// @nodoc
abstract mixin class $PickedBandEditPhotoCopyWith<$Res> implements $BandEditPhotoCopyWith<$Res> {
  factory $PickedBandEditPhotoCopyWith(PickedBandEditPhoto value, $Res Function(PickedBandEditPhoto) _then) = _$PickedBandEditPhotoCopyWithImpl;
@useResult
$Res call({
 PickedPhoto photo
});




}
/// @nodoc
class _$PickedBandEditPhotoCopyWithImpl<$Res>
    implements $PickedBandEditPhotoCopyWith<$Res> {
  _$PickedBandEditPhotoCopyWithImpl(this._self, this._then);

  final PickedBandEditPhoto _self;
  final $Res Function(PickedBandEditPhoto) _then;

/// Create a copy of BandEditPhoto
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? photo = null,}) {
  return _then(PickedBandEditPhoto(
null == photo ? _self.photo : photo // ignore: cast_nullable_to_non_nullable
as PickedPhoto,
  ));
}


}

/// @nodoc
mixin _$BandEditState implements DiagnosticableTreeMixin {

 BandEditStatus get status;/// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
 BandProfileForm? get original;/// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
/// 사진은 [photos], 새 대표 사진은 [profilePhoto]가 들고 저장할 때 주소로 바꿔 넣는다.
 BandProfileForm? get form;/// 입력이 멈춘 뒤 표시할 이름 형식 오류.
 BandNameProblem? get nameProblem;/// 고른 시·도의 시·군·구 선택지.
 AsyncValue<List<BandOption>> get districtOptions;/// 새로 고른 대표 사진. null이면 [BandProfileForm.profileImageUrl] 그대로다.
 PickedPhoto? get profilePhoto;/// `사진 및 영상` 칸 (표시 순서).
 List<BandEditPhoto> get photos;/// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
 bool get pickingPhoto;/// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
 PhotoPickProblem? get photoProblem;/// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
 bool get saving;/// 마지막 저장이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다. 입력은 그대로 둔다.
 BandFailureReason? get failure;/// 저장했다. 화면은 이 값이 생기면 닫는다.
 bool get saved;
/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandEditStateCopyWith<BandEditState> get copyWith => _$BandEditStateCopyWithImpl<BandEditState>(this as BandEditState, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as BandEditState;
  properties
    ..add(DiagnosticsProperty('type', 'BandEditState'))
    ..add(DiagnosticsProperty('status', _this.status))..add(DiagnosticsProperty('original', _this.original))..add(DiagnosticsProperty('form', _this.form))..add(DiagnosticsProperty('nameProblem', _this.nameProblem))..add(DiagnosticsProperty('districtOptions', _this.districtOptions))..add(DiagnosticsProperty('profilePhoto', _this.profilePhoto))..add(DiagnosticsProperty('photos', _this.photos))..add(DiagnosticsProperty('pickingPhoto', _this.pickingPhoto))..add(DiagnosticsProperty('photoProblem', _this.photoProblem))..add(DiagnosticsProperty('saving', _this.saving))..add(DiagnosticsProperty('failure', _this.failure))..add(DiagnosticsProperty('saved', _this.saved));
}

@override
bool operator ==(Object other) {
  final _this = this as BandEditState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandEditState&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.original, _this.original) || other.original == _this.original)&&(identical(other.form, _this.form) || other.form == _this.form)&&(identical(other.nameProblem, _this.nameProblem) || other.nameProblem == _this.nameProblem)&&(identical(other.districtOptions, _this.districtOptions) || other.districtOptions == _this.districtOptions)&&(identical(other.profilePhoto, _this.profilePhoto) || other.profilePhoto == _this.profilePhoto)&&const DeepCollectionEquality().equals(other.photos, _this.photos)&&(identical(other.pickingPhoto, _this.pickingPhoto) || other.pickingPhoto == _this.pickingPhoto)&&(identical(other.photoProblem, _this.photoProblem) || other.photoProblem == _this.photoProblem)&&(identical(other.saving, _this.saving) || other.saving == _this.saving)&&(identical(other.failure, _this.failure) || other.failure == _this.failure)&&(identical(other.saved, _this.saved) || other.saved == _this.saved));
}


@override
int get hashCode {
  final _this = this as BandEditState;
  return Object.hash(runtimeType,_this.status,_this.original,_this.form,_this.nameProblem,_this.districtOptions,_this.profilePhoto,const DeepCollectionEquality().hash(_this.photos),_this.pickingPhoto,_this.photoProblem,_this.saving,_this.failure,_this.saved);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BandEditState;
  return 'BandEditState(status: ${_this.status}, original: ${_this.original}, form: ${_this.form}, nameProblem: ${_this.nameProblem}, districtOptions: ${_this.districtOptions}, profilePhoto: ${_this.profilePhoto}, photos: ${_this.photos}, pickingPhoto: ${_this.pickingPhoto}, photoProblem: ${_this.photoProblem}, saving: ${_this.saving}, failure: ${_this.failure}, saved: ${_this.saved})';
}


}

/// @nodoc
abstract mixin class $BandEditStateCopyWith<$Res>  {
  factory $BandEditStateCopyWith(BandEditState value, $Res Function(BandEditState) _then) = _$BandEditStateCopyWithImpl;
@useResult
$Res call({
 BandEditStatus status, BandProfileForm? original, BandProfileForm? form, BandNameProblem? nameProblem, AsyncValue<List<BandOption>> districtOptions, PickedPhoto? profilePhoto, List<BandEditPhoto> photos, bool pickingPhoto, PhotoPickProblem? photoProblem, bool saving, BandFailureReason? failure, bool saved
});


$BandProfileFormCopyWith<$Res>? get original;$BandProfileFormCopyWith<$Res>? get form;

}
/// @nodoc
class _$BandEditStateCopyWithImpl<$Res>
    implements $BandEditStateCopyWith<$Res> {
  _$BandEditStateCopyWithImpl(this._self, this._then);

  final BandEditState _self;
  final $Res Function(BandEditState) _then;

/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? original = freezed,Object? form = freezed,Object? nameProblem = freezed,Object? districtOptions = null,Object? profilePhoto = freezed,Object? photos = null,Object? pickingPhoto = null,Object? photoProblem = freezed,Object? saving = null,Object? failure = freezed,Object? saved = null,}) {
  return _then(BandEditState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BandEditStatus,original: freezed == original ? _self.original : original // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,form: freezed == form ? _self.form : form // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,nameProblem: freezed == nameProblem ? _self.nameProblem : nameProblem // ignore: cast_nullable_to_non_nullable
as BandNameProblem?,districtOptions: null == districtOptions ? _self.districtOptions : districtOptions // ignore: cast_nullable_to_non_nullable
as AsyncValue<List<BandOption>>,profilePhoto: freezed == profilePhoto ? _self.profilePhoto : profilePhoto // ignore: cast_nullable_to_non_nullable
as PickedPhoto?,photos: null == photos ? _self.photos : photos // ignore: cast_nullable_to_non_nullable
as List<BandEditPhoto>,pickingPhoto: null == pickingPhoto ? _self.pickingPhoto : pickingPhoto // ignore: cast_nullable_to_non_nullable
as bool,photoProblem: freezed == photoProblem ? _self.photoProblem : photoProblem // ignore: cast_nullable_to_non_nullable
as PhotoPickProblem?,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,failure: freezed == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,saved: null == saved ? _self.saved : saved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BandProfileFormCopyWith<$Res>? get original {
    if (_self.original == null) {
    return null;
  }

  return $BandProfileFormCopyWith<$Res>(_self.original!, (value) {
    return _then(_self.copyWith(original: value));
  });
}/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BandProfileFormCopyWith<$Res>? get form {
    if (_self.form == null) {
    return null;
  }

  return $BandProfileFormCopyWith<$Res>(_self.form!, (value) {
    return _then(_self.copyWith(form: value));
  });
}
}


/// Adds pattern-matching-related methods to [BandEditState].
extension BandEditStatePatterns on BandEditState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandEditState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandEditState value)  $default,){
final _that = this;
switch (_that) {
case _BandEditState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandEditState value)?  $default,){
final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameProblem? nameProblem,  AsyncValue<List<BandOption>> districtOptions,  PickedPhoto? profilePhoto,  List<BandEditPhoto> photos,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool saving,  BandFailureReason? failure,  bool saved)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
return $default(_that.status,_that.original,_that.form,_that.nameProblem,_that.districtOptions,_that.profilePhoto,_that.photos,_that.pickingPhoto,_that.photoProblem,_that.saving,_that.failure,_that.saved);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameProblem? nameProblem,  AsyncValue<List<BandOption>> districtOptions,  PickedPhoto? profilePhoto,  List<BandEditPhoto> photos,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool saving,  BandFailureReason? failure,  bool saved)  $default,) {final _that = this;
switch (_that) {
case _BandEditState():
return $default(_that.status,_that.original,_that.form,_that.nameProblem,_that.districtOptions,_that.profilePhoto,_that.photos,_that.pickingPhoto,_that.photoProblem,_that.saving,_that.failure,_that.saved);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameProblem? nameProblem,  AsyncValue<List<BandOption>> districtOptions,  PickedPhoto? profilePhoto,  List<BandEditPhoto> photos,  bool pickingPhoto,  PhotoPickProblem? photoProblem,  bool saving,  BandFailureReason? failure,  bool saved)?  $default,) {final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
return $default(_that.status,_that.original,_that.form,_that.nameProblem,_that.districtOptions,_that.profilePhoto,_that.photos,_that.pickingPhoto,_that.photoProblem,_that.saving,_that.failure,_that.saved);case _:
  return null;

}
}

}

/// @nodoc


class _BandEditState extends BandEditState with DiagnosticableTreeMixin {
  const _BandEditState({this.status = BandEditStatus.loading, this.original, this.form, this.nameProblem, this.districtOptions = const AsyncData<List<BandOption>>([]), this.profilePhoto,  List<BandEditPhoto> photos = const <BandEditPhoto>[], this.pickingPhoto = false, this.photoProblem, this.saving = false, this.failure, this.saved = false}): _photos = photos,super._();
  

@override@JsonKey() final  BandEditStatus status;
/// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
@override final  BandProfileForm? original;
/// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
/// 사진은 [photos], 새 대표 사진은 [profilePhoto]가 들고 저장할 때 주소로 바꿔 넣는다.
@override final  BandProfileForm? form;
/// 입력이 멈춘 뒤 표시할 이름 형식 오류.
@override final  BandNameProblem? nameProblem;
/// 고른 시·도의 시·군·구 선택지.
@override@JsonKey() final  AsyncValue<List<BandOption>> districtOptions;
/// 새로 고른 대표 사진. null이면 [BandProfileForm.profileImageUrl] 그대로다.
@override final  PickedPhoto? profilePhoto;
/// `사진 및 영상` 칸 (표시 순서).
 final  List<BandEditPhoto> _photos;
/// `사진 및 영상` 칸 (표시 순서).
@override@JsonKey() List<BandEditPhoto> get photos {
  if (_photos is EqualUnmodifiableListView) return _photos;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_photos);
}

/// 앨범·카메라가 열려 있다. 그사이 다시 열지 않는다.
@override@JsonKey() final  bool pickingPhoto;
/// 방금 사진을 고르지 못한 이유. 화면은 이 값이 생길 때 안내를 띄운다.
@override final  PhotoPickProblem? photoProblem;
/// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
@override@JsonKey() final  bool saving;
/// 마지막 저장이 실패한 이유. 화면은 이 값이 생길 때 안내를 띄운다. 입력은 그대로 둔다.
@override final  BandFailureReason? failure;
/// 저장했다. 화면은 이 값이 생기면 닫는다.
@override@JsonKey() final  bool saved;

/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandEditStateCopyWith<_BandEditState> get copyWith => __$BandEditStateCopyWithImpl<_BandEditState>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandEditState'))
    ..add(DiagnosticsProperty('status', status))..add(DiagnosticsProperty('original', original))..add(DiagnosticsProperty('form', form))..add(DiagnosticsProperty('nameProblem', nameProblem))..add(DiagnosticsProperty('districtOptions', districtOptions))..add(DiagnosticsProperty('profilePhoto', profilePhoto))..add(DiagnosticsProperty('photos', photos))..add(DiagnosticsProperty('pickingPhoto', pickingPhoto))..add(DiagnosticsProperty('photoProblem', photoProblem))..add(DiagnosticsProperty('saving', saving))..add(DiagnosticsProperty('failure', failure))..add(DiagnosticsProperty('saved', saved));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandEditState&&(identical(other.status, status) || other.status == status)&&(identical(other.original, original) || other.original == original)&&(identical(other.form, form) || other.form == form)&&(identical(other.nameProblem, nameProblem) || other.nameProblem == nameProblem)&&(identical(other.districtOptions, districtOptions) || other.districtOptions == districtOptions)&&(identical(other.profilePhoto, profilePhoto) || other.profilePhoto == profilePhoto)&&const DeepCollectionEquality().equals(other.photos, _photos)&&(identical(other.pickingPhoto, pickingPhoto) || other.pickingPhoto == pickingPhoto)&&(identical(other.photoProblem, photoProblem) || other.photoProblem == photoProblem)&&(identical(other.saving, saving) || other.saving == saving)&&(identical(other.failure, failure) || other.failure == failure)&&(identical(other.saved, saved) || other.saved == saved));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,original,form,nameProblem,districtOptions,profilePhoto,const DeepCollectionEquality().hash(_photos),pickingPhoto,photoProblem,saving,failure,saved);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandEditState(status: $status, original: $original, form: $form, nameProblem: $nameProblem, districtOptions: $districtOptions, profilePhoto: $profilePhoto, photos: $photos, pickingPhoto: $pickingPhoto, photoProblem: $photoProblem, saving: $saving, failure: $failure, saved: $saved)';
}


}

/// @nodoc
abstract mixin class _$BandEditStateCopyWith<$Res> implements $BandEditStateCopyWith<$Res> {
  factory _$BandEditStateCopyWith(_BandEditState value, $Res Function(_BandEditState) _then) = __$BandEditStateCopyWithImpl;
@override @useResult
$Res call({
 BandEditStatus status, BandProfileForm? original, BandProfileForm? form, BandNameProblem? nameProblem, AsyncValue<List<BandOption>> districtOptions, PickedPhoto? profilePhoto, List<BandEditPhoto> photos, bool pickingPhoto, PhotoPickProblem? photoProblem, bool saving, BandFailureReason? failure, bool saved
});


@override $BandProfileFormCopyWith<$Res>? get original;@override $BandProfileFormCopyWith<$Res>? get form;

}
/// @nodoc
class __$BandEditStateCopyWithImpl<$Res>
    implements _$BandEditStateCopyWith<$Res> {
  __$BandEditStateCopyWithImpl(this._self, this._then);

  final _BandEditState _self;
  final $Res Function(_BandEditState) _then;

/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? original = freezed,Object? form = freezed,Object? nameProblem = freezed,Object? districtOptions = null,Object? profilePhoto = freezed,Object? photos = null,Object? pickingPhoto = null,Object? photoProblem = freezed,Object? saving = null,Object? failure = freezed,Object? saved = null,}) {
  return _then(_BandEditState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BandEditStatus,original: freezed == original ? _self.original : original // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,form: freezed == form ? _self.form : form // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,nameProblem: freezed == nameProblem ? _self.nameProblem : nameProblem // ignore: cast_nullable_to_non_nullable
as BandNameProblem?,districtOptions: null == districtOptions ? _self.districtOptions : districtOptions // ignore: cast_nullable_to_non_nullable
as AsyncValue<List<BandOption>>,profilePhoto: freezed == profilePhoto ? _self.profilePhoto : profilePhoto // ignore: cast_nullable_to_non_nullable
as PickedPhoto?,photos: null == photos ? _self._photos : photos // ignore: cast_nullable_to_non_nullable
as List<BandEditPhoto>,pickingPhoto: null == pickingPhoto ? _self.pickingPhoto : pickingPhoto // ignore: cast_nullable_to_non_nullable
as bool,photoProblem: freezed == photoProblem ? _self.photoProblem : photoProblem // ignore: cast_nullable_to_non_nullable
as PhotoPickProblem?,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
as bool,failure: freezed == failure ? _self.failure : failure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,saved: null == saved ? _self.saved : saved // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BandProfileFormCopyWith<$Res>? get original {
    if (_self.original == null) {
    return null;
  }

  return $BandProfileFormCopyWith<$Res>(_self.original!, (value) {
    return _then(_self.copyWith(original: value));
  });
}/// Create a copy of BandEditState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BandProfileFormCopyWith<$Res>? get form {
    if (_self.form == null) {
    return null;
  }

  return $BandProfileFormCopyWith<$Res>(_self.form!, (value) {
    return _then(_self.copyWith(form: value));
  });
}
}

// dart format on

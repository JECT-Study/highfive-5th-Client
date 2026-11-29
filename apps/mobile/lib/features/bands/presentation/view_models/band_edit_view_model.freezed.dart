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
mixin _$BandEditState implements DiagnosticableTreeMixin {

 BandEditStatus get status;/// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
 BandProfileForm? get original;/// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
 BandProfileForm? get form;/// 바꾼 이름의 확인 결과. 이름을 고치면 null. 원래 이름이면 확인하지 않는다.
 BandNameCheckResult? get nameCheck; bool get checkingName; BandFailureReason? get nameCheckFailure;/// 방금 지운 SNS 주소와 자리. "되돌리기"가 쓴다. 다른 SNS 입력을 하면 버린다.
 ({int index, String url,})? get removedSnsUrl;/// 저장 중. 버튼은 로딩으로 보이고 다시 눌리지 않는다.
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
    ..add(DiagnosticsProperty('status', _this.status))..add(DiagnosticsProperty('original', _this.original))..add(DiagnosticsProperty('form', _this.form))..add(DiagnosticsProperty('nameCheck', _this.nameCheck))..add(DiagnosticsProperty('checkingName', _this.checkingName))..add(DiagnosticsProperty('nameCheckFailure', _this.nameCheckFailure))..add(DiagnosticsProperty('removedSnsUrl', _this.removedSnsUrl))..add(DiagnosticsProperty('saving', _this.saving))..add(DiagnosticsProperty('failure', _this.failure))..add(DiagnosticsProperty('saved', _this.saved));
}

@override
bool operator ==(Object other) {
  final _this = this as BandEditState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandEditState&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.original, _this.original) || other.original == _this.original)&&(identical(other.form, _this.form) || other.form == _this.form)&&(identical(other.nameCheck, _this.nameCheck) || other.nameCheck == _this.nameCheck)&&(identical(other.checkingName, _this.checkingName) || other.checkingName == _this.checkingName)&&(identical(other.nameCheckFailure, _this.nameCheckFailure) || other.nameCheckFailure == _this.nameCheckFailure)&&(identical(other.removedSnsUrl, _this.removedSnsUrl) || other.removedSnsUrl == _this.removedSnsUrl)&&(identical(other.saving, _this.saving) || other.saving == _this.saving)&&(identical(other.failure, _this.failure) || other.failure == _this.failure)&&(identical(other.saved, _this.saved) || other.saved == _this.saved));
}


@override
int get hashCode {
  final _this = this as BandEditState;
  return Object.hash(runtimeType,_this.status,_this.original,_this.form,_this.nameCheck,_this.checkingName,_this.nameCheckFailure,_this.removedSnsUrl,_this.saving,_this.failure,_this.saved);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BandEditState;
  return 'BandEditState(status: ${_this.status}, original: ${_this.original}, form: ${_this.form}, nameCheck: ${_this.nameCheck}, checkingName: ${_this.checkingName}, nameCheckFailure: ${_this.nameCheckFailure}, removedSnsUrl: ${_this.removedSnsUrl}, saving: ${_this.saving}, failure: ${_this.failure}, saved: ${_this.saved})';
}


}

/// @nodoc
abstract mixin class $BandEditStateCopyWith<$Res>  {
  factory $BandEditStateCopyWith(BandEditState value, $Res Function(BandEditState) _then) = _$BandEditStateCopyWithImpl;
@useResult
$Res call({
 BandEditStatus status, BandProfileForm? original, BandProfileForm? form, BandNameCheckResult? nameCheck, bool checkingName, BandFailureReason? nameCheckFailure, ({int index, String url,})? removedSnsUrl, bool saving, BandFailureReason? failure, bool saved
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
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? original = freezed,Object? form = freezed,Object? nameCheck = freezed,Object? checkingName = null,Object? nameCheckFailure = freezed,Object? removedSnsUrl = freezed,Object? saving = null,Object? failure = freezed,Object? saved = null,}) {
  return _then(BandEditState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BandEditStatus,original: freezed == original ? _self.original : original // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,form: freezed == form ? _self.form : form // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,nameCheck: freezed == nameCheck ? _self.nameCheck : nameCheck // ignore: cast_nullable_to_non_nullable
as BandNameCheckResult?,checkingName: null == checkingName ? _self.checkingName : checkingName // ignore: cast_nullable_to_non_nullable
as bool,nameCheckFailure: freezed == nameCheckFailure ? _self.nameCheckFailure : nameCheckFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,removedSnsUrl: freezed == removedSnsUrl ? _self.removedSnsUrl : removedSnsUrl // ignore: cast_nullable_to_non_nullable
as ({int index, String url,})?,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  ({int index, String url,})? removedSnsUrl,  bool saving,  BandFailureReason? failure,  bool saved)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
return $default(_that.status,_that.original,_that.form,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.removedSnsUrl,_that.saving,_that.failure,_that.saved);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  ({int index, String url,})? removedSnsUrl,  bool saving,  BandFailureReason? failure,  bool saved)  $default,) {final _that = this;
switch (_that) {
case _BandEditState():
return $default(_that.status,_that.original,_that.form,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.removedSnsUrl,_that.saving,_that.failure,_that.saved);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( BandEditStatus status,  BandProfileForm? original,  BandProfileForm? form,  BandNameCheckResult? nameCheck,  bool checkingName,  BandFailureReason? nameCheckFailure,  ({int index, String url,})? removedSnsUrl,  bool saving,  BandFailureReason? failure,  bool saved)?  $default,) {final _that = this;
switch (_that) {
case _BandEditState() when $default != null:
return $default(_that.status,_that.original,_that.form,_that.nameCheck,_that.checkingName,_that.nameCheckFailure,_that.removedSnsUrl,_that.saving,_that.failure,_that.saved);case _:
  return null;

}
}

}

/// @nodoc


class _BandEditState extends BandEditState with DiagnosticableTreeMixin {
  const _BandEditState({this.status = BandEditStatus.loading, this.original, this.form, this.nameCheck, this.checkingName = false, this.nameCheckFailure, this.removedSnsUrl, this.saving = false, this.failure, this.saved = false}): super._();
  

@override@JsonKey() final  BandEditStatus status;
/// 서버에서 읽은 값. 바뀐 것이 있는지 이것과 비교한다.
@override final  BandProfileForm? original;
/// 고치는 중인 값. SNS 주소는 빈 줄도 담는다 (저장할 때 뺀다).
@override final  BandProfileForm? form;
/// 바꾼 이름의 확인 결과. 이름을 고치면 null. 원래 이름이면 확인하지 않는다.
@override final  BandNameCheckResult? nameCheck;
@override@JsonKey() final  bool checkingName;
@override final  BandFailureReason? nameCheckFailure;
/// 방금 지운 SNS 주소와 자리. "되돌리기"가 쓴다. 다른 SNS 입력을 하면 버린다.
@override final  ({int index, String url,})? removedSnsUrl;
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
    ..add(DiagnosticsProperty('status', status))..add(DiagnosticsProperty('original', original))..add(DiagnosticsProperty('form', form))..add(DiagnosticsProperty('nameCheck', nameCheck))..add(DiagnosticsProperty('checkingName', checkingName))..add(DiagnosticsProperty('nameCheckFailure', nameCheckFailure))..add(DiagnosticsProperty('removedSnsUrl', removedSnsUrl))..add(DiagnosticsProperty('saving', saving))..add(DiagnosticsProperty('failure', failure))..add(DiagnosticsProperty('saved', saved));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandEditState&&(identical(other.status, status) || other.status == status)&&(identical(other.original, original) || other.original == original)&&(identical(other.form, form) || other.form == form)&&(identical(other.nameCheck, nameCheck) || other.nameCheck == nameCheck)&&(identical(other.checkingName, checkingName) || other.checkingName == checkingName)&&(identical(other.nameCheckFailure, nameCheckFailure) || other.nameCheckFailure == nameCheckFailure)&&(identical(other.removedSnsUrl, removedSnsUrl) || other.removedSnsUrl == removedSnsUrl)&&(identical(other.saving, saving) || other.saving == saving)&&(identical(other.failure, failure) || other.failure == failure)&&(identical(other.saved, saved) || other.saved == saved));
}


@override
int get hashCode {
    return Object.hash(runtimeType,status,original,form,nameCheck,checkingName,nameCheckFailure,removedSnsUrl,saving,failure,saved);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandEditState(status: $status, original: $original, form: $form, nameCheck: $nameCheck, checkingName: $checkingName, nameCheckFailure: $nameCheckFailure, removedSnsUrl: $removedSnsUrl, saving: $saving, failure: $failure, saved: $saved)';
}


}

/// @nodoc
abstract mixin class _$BandEditStateCopyWith<$Res> implements $BandEditStateCopyWith<$Res> {
  factory _$BandEditStateCopyWith(_BandEditState value, $Res Function(_BandEditState) _then) = __$BandEditStateCopyWithImpl;
@override @useResult
$Res call({
 BandEditStatus status, BandProfileForm? original, BandProfileForm? form, BandNameCheckResult? nameCheck, bool checkingName, BandFailureReason? nameCheckFailure, ({int index, String url,})? removedSnsUrl, bool saving, BandFailureReason? failure, bool saved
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
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? original = freezed,Object? form = freezed,Object? nameCheck = freezed,Object? checkingName = null,Object? nameCheckFailure = freezed,Object? removedSnsUrl = freezed,Object? saving = null,Object? failure = freezed,Object? saved = null,}) {
  return _then(_BandEditState(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as BandEditStatus,original: freezed == original ? _self.original : original // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,form: freezed == form ? _self.form : form // ignore: cast_nullable_to_non_nullable
as BandProfileForm?,nameCheck: freezed == nameCheck ? _self.nameCheck : nameCheck // ignore: cast_nullable_to_non_nullable
as BandNameCheckResult?,checkingName: null == checkingName ? _self.checkingName : checkingName // ignore: cast_nullable_to_non_nullable
as bool,nameCheckFailure: freezed == nameCheckFailure ? _self.nameCheckFailure : nameCheckFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,removedSnsUrl: freezed == removedSnsUrl ? _self.removedSnsUrl : removedSnsUrl // ignore: cast_nullable_to_non_nullable
as ({int index, String url,})?,saving: null == saving ? _self.saving : saving // ignore: cast_nullable_to_non_nullable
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

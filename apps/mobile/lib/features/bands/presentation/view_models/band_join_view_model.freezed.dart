// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_join_view_model.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandJoinState implements DiagnosticableTreeMixin {

/// 대문자·영문·숫자로 맞춘 입력 (최대 4자리).
 String get code;/// 입력칸 아래 빨간 안내의 이유 (없는 코드·이미 합류…). 코드를 고치면 지운다.
 BandFailureReason? get codeFailure;/// 코드로 밴드를 찾는 중. 밴드 시작의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
 bool get previewing;/// 코드로 찾은 밴드. 확인 시트와 합류 완료 팝업이 요약으로 보인다.
 BandPreview? get band;/// 확인 시트가 열려 있다. 화면은 이 값이 켜지면 시트를 열고, 꺼지면 닫는다.
/// 켜져 있으면 [band]가 있다.
 bool get confirming;/// 합류하는 중. 시트의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
 bool get joining;/// 시트에서 합류가 실패한 이유 (연결 실패 등). 화면은 이 값이 생길 때 안내를 띄운다.
/// 없는 코드·이미 합류는 시트를 닫고 [codeFailure]로 옮긴다.
 BandFailureReason? get joinFailure;/// 합류한 밴드. 화면은 이 값이 생기면 홈으로 넘어가 합류 완료 팝업을 띄운다.
 JoinedBand? get joined;
/// Create a copy of BandJoinState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandJoinStateCopyWith<BandJoinState> get copyWith => _$BandJoinStateCopyWithImpl<BandJoinState>(this as BandJoinState, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
  final _this = this as BandJoinState;
  properties
    ..add(DiagnosticsProperty('type', 'BandJoinState'))
    ..add(DiagnosticsProperty('code', _this.code))..add(DiagnosticsProperty('codeFailure', _this.codeFailure))..add(DiagnosticsProperty('previewing', _this.previewing))..add(DiagnosticsProperty('band', _this.band))..add(DiagnosticsProperty('confirming', _this.confirming))..add(DiagnosticsProperty('joining', _this.joining))..add(DiagnosticsProperty('joinFailure', _this.joinFailure))..add(DiagnosticsProperty('joined', _this.joined));
}

@override
bool operator ==(Object other) {
  final _this = this as BandJoinState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandJoinState&&(identical(other.code, _this.code) || other.code == _this.code)&&(identical(other.codeFailure, _this.codeFailure) || other.codeFailure == _this.codeFailure)&&(identical(other.previewing, _this.previewing) || other.previewing == _this.previewing)&&(identical(other.band, _this.band) || other.band == _this.band)&&(identical(other.confirming, _this.confirming) || other.confirming == _this.confirming)&&(identical(other.joining, _this.joining) || other.joining == _this.joining)&&(identical(other.joinFailure, _this.joinFailure) || other.joinFailure == _this.joinFailure)&&(identical(other.joined, _this.joined) || other.joined == _this.joined));
}


@override
int get hashCode {
  final _this = this as BandJoinState;
  return Object.hash(runtimeType,_this.code,_this.codeFailure,_this.previewing,_this.band,_this.confirming,_this.joining,_this.joinFailure,_this.joined);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
  final _this = this as BandJoinState;
  return 'BandJoinState(code: ${_this.code}, codeFailure: ${_this.codeFailure}, previewing: ${_this.previewing}, band: ${_this.band}, confirming: ${_this.confirming}, joining: ${_this.joining}, joinFailure: ${_this.joinFailure}, joined: ${_this.joined})';
}


}

/// @nodoc
abstract mixin class $BandJoinStateCopyWith<$Res>  {
  factory $BandJoinStateCopyWith(BandJoinState value, $Res Function(BandJoinState) _then) = _$BandJoinStateCopyWithImpl;
@useResult
$Res call({
 String code, BandFailureReason? codeFailure, bool previewing, BandPreview? band, bool confirming, bool joining, BandFailureReason? joinFailure, JoinedBand? joined
});




}
/// @nodoc
class _$BandJoinStateCopyWithImpl<$Res>
    implements $BandJoinStateCopyWith<$Res> {
  _$BandJoinStateCopyWithImpl(this._self, this._then);

  final BandJoinState _self;
  final $Res Function(BandJoinState) _then;

/// Create a copy of BandJoinState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? code = null,Object? codeFailure = freezed,Object? previewing = null,Object? band = freezed,Object? confirming = null,Object? joining = null,Object? joinFailure = freezed,Object? joined = freezed,}) {
  return _then(BandJoinState(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,codeFailure: freezed == codeFailure ? _self.codeFailure : codeFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,previewing: null == previewing ? _self.previewing : previewing // ignore: cast_nullable_to_non_nullable
as bool,band: freezed == band ? _self.band : band // ignore: cast_nullable_to_non_nullable
as BandPreview?,confirming: null == confirming ? _self.confirming : confirming // ignore: cast_nullable_to_non_nullable
as bool,joining: null == joining ? _self.joining : joining // ignore: cast_nullable_to_non_nullable
as bool,joinFailure: freezed == joinFailure ? _self.joinFailure : joinFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,joined: freezed == joined ? _self.joined : joined // ignore: cast_nullable_to_non_nullable
as JoinedBand?,
  ));
}

}


/// Adds pattern-matching-related methods to [BandJoinState].
extension BandJoinStatePatterns on BandJoinState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandJoinState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandJoinState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandJoinState value)  $default,){
final _that = this;
switch (_that) {
case _BandJoinState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandJoinState value)?  $default,){
final _that = this;
switch (_that) {
case _BandJoinState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String code,  BandFailureReason? codeFailure,  bool previewing,  BandPreview? band,  bool confirming,  bool joining,  BandFailureReason? joinFailure,  JoinedBand? joined)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandJoinState() when $default != null:
return $default(_that.code,_that.codeFailure,_that.previewing,_that.band,_that.confirming,_that.joining,_that.joinFailure,_that.joined);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String code,  BandFailureReason? codeFailure,  bool previewing,  BandPreview? band,  bool confirming,  bool joining,  BandFailureReason? joinFailure,  JoinedBand? joined)  $default,) {final _that = this;
switch (_that) {
case _BandJoinState():
return $default(_that.code,_that.codeFailure,_that.previewing,_that.band,_that.confirming,_that.joining,_that.joinFailure,_that.joined);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String code,  BandFailureReason? codeFailure,  bool previewing,  BandPreview? band,  bool confirming,  bool joining,  BandFailureReason? joinFailure,  JoinedBand? joined)?  $default,) {final _that = this;
switch (_that) {
case _BandJoinState() when $default != null:
return $default(_that.code,_that.codeFailure,_that.previewing,_that.band,_that.confirming,_that.joining,_that.joinFailure,_that.joined);case _:
  return null;

}
}

}

/// @nodoc


class _BandJoinState extends BandJoinState with DiagnosticableTreeMixin {
  const _BandJoinState({this.code = '', this.codeFailure, this.previewing = false, this.band, this.confirming = false, this.joining = false, this.joinFailure, this.joined}): super._();
  

/// 대문자·영문·숫자로 맞춘 입력 (최대 4자리).
@override@JsonKey() final  String code;
/// 입력칸 아래 빨간 안내의 이유 (없는 코드·이미 합류…). 코드를 고치면 지운다.
@override final  BandFailureReason? codeFailure;
/// 코드로 밴드를 찾는 중. 밴드 시작의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
@override@JsonKey() final  bool previewing;
/// 코드로 찾은 밴드. 확인 시트와 합류 완료 팝업이 요약으로 보인다.
@override final  BandPreview? band;
/// 확인 시트가 열려 있다. 화면은 이 값이 켜지면 시트를 열고, 꺼지면 닫는다.
/// 켜져 있으면 [band]가 있다.
@override@JsonKey() final  bool confirming;
/// 합류하는 중. 시트의 "다음"은 로딩으로 보이고 다시 눌리지 않는다.
@override@JsonKey() final  bool joining;
/// 시트에서 합류가 실패한 이유 (연결 실패 등). 화면은 이 값이 생길 때 안내를 띄운다.
/// 없는 코드·이미 합류는 시트를 닫고 [codeFailure]로 옮긴다.
@override final  BandFailureReason? joinFailure;
/// 합류한 밴드. 화면은 이 값이 생기면 홈으로 넘어가 합류 완료 팝업을 띄운다.
@override final  JoinedBand? joined;

/// Create a copy of BandJoinState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandJoinStateCopyWith<_BandJoinState> get copyWith => __$BandJoinStateCopyWithImpl<_BandJoinState>(this, _$identity);


@override
void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    properties
    ..add(DiagnosticsProperty('type', 'BandJoinState'))
    ..add(DiagnosticsProperty('code', code))..add(DiagnosticsProperty('codeFailure', codeFailure))..add(DiagnosticsProperty('previewing', previewing))..add(DiagnosticsProperty('band', band))..add(DiagnosticsProperty('confirming', confirming))..add(DiagnosticsProperty('joining', joining))..add(DiagnosticsProperty('joinFailure', joinFailure))..add(DiagnosticsProperty('joined', joined));
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandJoinState&&(identical(other.code, code) || other.code == code)&&(identical(other.codeFailure, codeFailure) || other.codeFailure == codeFailure)&&(identical(other.previewing, previewing) || other.previewing == previewing)&&(identical(other.band, band) || other.band == band)&&(identical(other.confirming, confirming) || other.confirming == confirming)&&(identical(other.joining, joining) || other.joining == joining)&&(identical(other.joinFailure, joinFailure) || other.joinFailure == joinFailure)&&(identical(other.joined, joined) || other.joined == joined));
}


@override
int get hashCode {
    return Object.hash(runtimeType,code,codeFailure,previewing,band,confirming,joining,joinFailure,joined);
}

@override
String toString({ DiagnosticLevel minLevel = DiagnosticLevel.info }) {
    return 'BandJoinState(code: $code, codeFailure: $codeFailure, previewing: $previewing, band: $band, confirming: $confirming, joining: $joining, joinFailure: $joinFailure, joined: $joined)';
}


}

/// @nodoc
abstract mixin class _$BandJoinStateCopyWith<$Res> implements $BandJoinStateCopyWith<$Res> {
  factory _$BandJoinStateCopyWith(_BandJoinState value, $Res Function(_BandJoinState) _then) = __$BandJoinStateCopyWithImpl;
@override @useResult
$Res call({
 String code, BandFailureReason? codeFailure, bool previewing, BandPreview? band, bool confirming, bool joining, BandFailureReason? joinFailure, JoinedBand? joined
});




}
/// @nodoc
class __$BandJoinStateCopyWithImpl<$Res>
    implements _$BandJoinStateCopyWith<$Res> {
  __$BandJoinStateCopyWithImpl(this._self, this._then);

  final _BandJoinState _self;
  final $Res Function(_BandJoinState) _then;

/// Create a copy of BandJoinState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? code = null,Object? codeFailure = freezed,Object? previewing = null,Object? band = freezed,Object? confirming = null,Object? joining = null,Object? joinFailure = freezed,Object? joined = freezed,}) {
  return _then(_BandJoinState(
code: null == code ? _self.code : code // ignore: cast_nullable_to_non_nullable
as String,codeFailure: freezed == codeFailure ? _self.codeFailure : codeFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,previewing: null == previewing ? _self.previewing : previewing // ignore: cast_nullable_to_non_nullable
as bool,band: freezed == band ? _self.band : band // ignore: cast_nullable_to_non_nullable
as BandPreview?,confirming: null == confirming ? _self.confirming : confirming // ignore: cast_nullable_to_non_nullable
as bool,joining: null == joining ? _self.joining : joining // ignore: cast_nullable_to_non_nullable
as bool,joinFailure: freezed == joinFailure ? _self.joinFailure : joinFailure // ignore: cast_nullable_to_non_nullable
as BandFailureReason?,joined: freezed == joined ? _self.joined : joined // ignore: cast_nullable_to_non_nullable
as JoinedBand?,
  ));
}


}

// dart format on

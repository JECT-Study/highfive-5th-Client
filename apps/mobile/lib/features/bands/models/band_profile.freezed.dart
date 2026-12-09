// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'band_profile.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$BandProfile {

 int get bandId; String get name; String? get profileImageUrl; List<String> get genres;/// 연주 기간(수준). 예: `1~3년 연주`.
 String? get careerLevel; String? get region; String get intro;/// 현재 계정이 이 밴드의 팀원인지. 서버가 판단한 값만 쓰고 팀원 목록으로 추정하지 않는다.
 bool get isMyBand;/// 현재 계정이 이 밴드의 대표자인지 (서버 `myRole`). 대표자만 팀원 관리(위임·내보내기) 메뉴를 본다.
 bool get amLeader;/// 합류 코드. 팀원에게만 내려오고 다른 팀에는 null이다.
 String? get inviteCode; List<BandMedia> get media; List<BandConcert> get concerts; List<BandMember> get members; List<BandSnsLink> get snsLinks;
/// Create a copy of BandProfile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandProfileCopyWith<BandProfile> get copyWith => _$BandProfileCopyWithImpl<BandProfile>(this as BandProfile, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandProfile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandProfile&&(identical(other.bandId, _this.bandId) || other.bandId == _this.bandId)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.profileImageUrl, _this.profileImageUrl) || other.profileImageUrl == _this.profileImageUrl)&&const DeepCollectionEquality().equals(other.genres, _this.genres)&&(identical(other.careerLevel, _this.careerLevel) || other.careerLevel == _this.careerLevel)&&(identical(other.region, _this.region) || other.region == _this.region)&&(identical(other.intro, _this.intro) || other.intro == _this.intro)&&(identical(other.isMyBand, _this.isMyBand) || other.isMyBand == _this.isMyBand)&&(identical(other.amLeader, _this.amLeader) || other.amLeader == _this.amLeader)&&(identical(other.inviteCode, _this.inviteCode) || other.inviteCode == _this.inviteCode)&&const DeepCollectionEquality().equals(other.media, _this.media)&&const DeepCollectionEquality().equals(other.concerts, _this.concerts)&&const DeepCollectionEquality().equals(other.members, _this.members)&&const DeepCollectionEquality().equals(other.snsLinks, _this.snsLinks));
}


@override
int get hashCode {
  final _this = this as BandProfile;
  return Object.hash(runtimeType,_this.bandId,_this.name,_this.profileImageUrl,const DeepCollectionEquality().hash(_this.genres),_this.careerLevel,_this.region,_this.intro,_this.isMyBand,_this.amLeader,_this.inviteCode,const DeepCollectionEquality().hash(_this.media),const DeepCollectionEquality().hash(_this.concerts),const DeepCollectionEquality().hash(_this.members),const DeepCollectionEquality().hash(_this.snsLinks));
}

@override
String toString() {
  final _this = this as BandProfile;
  return 'BandProfile(bandId: ${_this.bandId}, name: ${_this.name}, profileImageUrl: ${_this.profileImageUrl}, genres: ${_this.genres}, careerLevel: ${_this.careerLevel}, region: ${_this.region}, intro: ${_this.intro}, isMyBand: ${_this.isMyBand}, amLeader: ${_this.amLeader}, inviteCode: ${_this.inviteCode}, media: ${_this.media}, concerts: ${_this.concerts}, members: ${_this.members}, snsLinks: ${_this.snsLinks})';
}


}

/// @nodoc
abstract mixin class $BandProfileCopyWith<$Res>  {
  factory $BandProfileCopyWith(BandProfile value, $Res Function(BandProfile) _then) = _$BandProfileCopyWithImpl;
@useResult
$Res call({
 int bandId, String name, String? profileImageUrl, List<String> genres, String? careerLevel, String? region, String intro, bool isMyBand, bool amLeader, String? inviteCode, List<BandMedia> media, List<BandConcert> concerts, List<BandMember> members, List<BandSnsLink> snsLinks
});




}
/// @nodoc
class _$BandProfileCopyWithImpl<$Res>
    implements $BandProfileCopyWith<$Res> {
  _$BandProfileCopyWithImpl(this._self, this._then);

  final BandProfile _self;
  final $Res Function(BandProfile) _then;

/// Create a copy of BandProfile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? bandId = null,Object? name = null,Object? profileImageUrl = freezed,Object? genres = null,Object? careerLevel = freezed,Object? region = freezed,Object? intro = null,Object? isMyBand = null,Object? amLeader = null,Object? inviteCode = freezed,Object? media = null,Object? concerts = null,Object? members = null,Object? snsLinks = null,}) {
  return _then(BandProfile(
bandId: null == bandId ? _self.bandId : bandId // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,genres: null == genres ? _self.genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,region: freezed == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String?,intro: null == intro ? _self.intro : intro // ignore: cast_nullable_to_non_nullable
as String,isMyBand: null == isMyBand ? _self.isMyBand : isMyBand // ignore: cast_nullable_to_non_nullable
as bool,amLeader: null == amLeader ? _self.amLeader : amLeader // ignore: cast_nullable_to_non_nullable
as bool,inviteCode: freezed == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String?,media: null == media ? _self.media : media // ignore: cast_nullable_to_non_nullable
as List<BandMedia>,concerts: null == concerts ? _self.concerts : concerts // ignore: cast_nullable_to_non_nullable
as List<BandConcert>,members: null == members ? _self.members : members // ignore: cast_nullable_to_non_nullable
as List<BandMember>,snsLinks: null == snsLinks ? _self.snsLinks : snsLinks // ignore: cast_nullable_to_non_nullable
as List<BandSnsLink>,
  ));
}

}


/// Adds pattern-matching-related methods to [BandProfile].
extension BandProfilePatterns on BandProfile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandProfile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandProfile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandProfile value)  $default,){
final _that = this;
switch (_that) {
case _BandProfile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandProfile value)?  $default,){
final _that = this;
switch (_that) {
case _BandProfile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int bandId,  String name,  String? profileImageUrl,  List<String> genres,  String? careerLevel,  String? region,  String intro,  bool isMyBand,  bool amLeader,  String? inviteCode,  List<BandMedia> media,  List<BandConcert> concerts,  List<BandMember> members,  List<BandSnsLink> snsLinks)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandProfile() when $default != null:
return $default(_that.bandId,_that.name,_that.profileImageUrl,_that.genres,_that.careerLevel,_that.region,_that.intro,_that.isMyBand,_that.amLeader,_that.inviteCode,_that.media,_that.concerts,_that.members,_that.snsLinks);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int bandId,  String name,  String? profileImageUrl,  List<String> genres,  String? careerLevel,  String? region,  String intro,  bool isMyBand,  bool amLeader,  String? inviteCode,  List<BandMedia> media,  List<BandConcert> concerts,  List<BandMember> members,  List<BandSnsLink> snsLinks)  $default,) {final _that = this;
switch (_that) {
case _BandProfile():
return $default(_that.bandId,_that.name,_that.profileImageUrl,_that.genres,_that.careerLevel,_that.region,_that.intro,_that.isMyBand,_that.amLeader,_that.inviteCode,_that.media,_that.concerts,_that.members,_that.snsLinks);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int bandId,  String name,  String? profileImageUrl,  List<String> genres,  String? careerLevel,  String? region,  String intro,  bool isMyBand,  bool amLeader,  String? inviteCode,  List<BandMedia> media,  List<BandConcert> concerts,  List<BandMember> members,  List<BandSnsLink> snsLinks)?  $default,) {final _that = this;
switch (_that) {
case _BandProfile() when $default != null:
return $default(_that.bandId,_that.name,_that.profileImageUrl,_that.genres,_that.careerLevel,_that.region,_that.intro,_that.isMyBand,_that.amLeader,_that.inviteCode,_that.media,_that.concerts,_that.members,_that.snsLinks);case _:
  return null;

}
}

}

/// @nodoc


class _BandProfile implements BandProfile {
  const _BandProfile({required this.bandId, required this.name, this.profileImageUrl,  List<String> genres = const <String>[], this.careerLevel, this.region, this.intro = '', required this.isMyBand, this.amLeader = false, this.inviteCode,  List<BandMedia> media = const <BandMedia>[],  List<BandConcert> concerts = const <BandConcert>[],  List<BandMember> members = const <BandMember>[],  List<BandSnsLink> snsLinks = const <BandSnsLink>[]}): _genres = genres,_media = media,_concerts = concerts,_members = members,_snsLinks = snsLinks;
  

@override final  int bandId;
@override final  String name;
@override final  String? profileImageUrl;
 final  List<String> _genres;
@override@JsonKey() List<String> get genres {
  if (_genres is EqualUnmodifiableListView) return _genres;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genres);
}

/// 연주 기간(수준). 예: `1~3년 연주`.
@override final  String? careerLevel;
@override final  String? region;
@override@JsonKey() final  String intro;
/// 현재 계정이 이 밴드의 팀원인지. 서버가 판단한 값만 쓰고 팀원 목록으로 추정하지 않는다.
@override final  bool isMyBand;
/// 현재 계정이 이 밴드의 대표자인지 (서버 `myRole`). 대표자만 팀원 관리(위임·내보내기) 메뉴를 본다.
@override@JsonKey() final  bool amLeader;
/// 합류 코드. 팀원에게만 내려오고 다른 팀에는 null이다.
@override final  String? inviteCode;
 final  List<BandMedia> _media;
@override@JsonKey() List<BandMedia> get media {
  if (_media is EqualUnmodifiableListView) return _media;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_media);
}

 final  List<BandConcert> _concerts;
@override@JsonKey() List<BandConcert> get concerts {
  if (_concerts is EqualUnmodifiableListView) return _concerts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_concerts);
}

 final  List<BandMember> _members;
@override@JsonKey() List<BandMember> get members {
  if (_members is EqualUnmodifiableListView) return _members;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_members);
}

 final  List<BandSnsLink> _snsLinks;
@override@JsonKey() List<BandSnsLink> get snsLinks {
  if (_snsLinks is EqualUnmodifiableListView) return _snsLinks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_snsLinks);
}


/// Create a copy of BandProfile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandProfileCopyWith<_BandProfile> get copyWith => __$BandProfileCopyWithImpl<_BandProfile>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandProfile&&(identical(other.bandId, bandId) || other.bandId == bandId)&&(identical(other.name, name) || other.name == name)&&(identical(other.profileImageUrl, profileImageUrl) || other.profileImageUrl == profileImageUrl)&&const DeepCollectionEquality().equals(other.genres, _genres)&&(identical(other.careerLevel, careerLevel) || other.careerLevel == careerLevel)&&(identical(other.region, region) || other.region == region)&&(identical(other.intro, intro) || other.intro == intro)&&(identical(other.isMyBand, isMyBand) || other.isMyBand == isMyBand)&&(identical(other.amLeader, amLeader) || other.amLeader == amLeader)&&(identical(other.inviteCode, inviteCode) || other.inviteCode == inviteCode)&&const DeepCollectionEquality().equals(other.media, _media)&&const DeepCollectionEquality().equals(other.concerts, _concerts)&&const DeepCollectionEquality().equals(other.members, _members)&&const DeepCollectionEquality().equals(other.snsLinks, _snsLinks));
}


@override
int get hashCode {
    return Object.hash(runtimeType,bandId,name,profileImageUrl,const DeepCollectionEquality().hash(_genres),careerLevel,region,intro,isMyBand,amLeader,inviteCode,const DeepCollectionEquality().hash(_media),const DeepCollectionEquality().hash(_concerts),const DeepCollectionEquality().hash(_members),const DeepCollectionEquality().hash(_snsLinks));
}

@override
String toString() {
    return 'BandProfile(bandId: $bandId, name: $name, profileImageUrl: $profileImageUrl, genres: $genres, careerLevel: $careerLevel, region: $region, intro: $intro, isMyBand: $isMyBand, amLeader: $amLeader, inviteCode: $inviteCode, media: $media, concerts: $concerts, members: $members, snsLinks: $snsLinks)';
}


}

/// @nodoc
abstract mixin class _$BandProfileCopyWith<$Res> implements $BandProfileCopyWith<$Res> {
  factory _$BandProfileCopyWith(_BandProfile value, $Res Function(_BandProfile) _then) = __$BandProfileCopyWithImpl;
@override @useResult
$Res call({
 int bandId, String name, String? profileImageUrl, List<String> genres, String? careerLevel, String? region, String intro, bool isMyBand, bool amLeader, String? inviteCode, List<BandMedia> media, List<BandConcert> concerts, List<BandMember> members, List<BandSnsLink> snsLinks
});




}
/// @nodoc
class __$BandProfileCopyWithImpl<$Res>
    implements _$BandProfileCopyWith<$Res> {
  __$BandProfileCopyWithImpl(this._self, this._then);

  final _BandProfile _self;
  final $Res Function(_BandProfile) _then;

/// Create a copy of BandProfile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? bandId = null,Object? name = null,Object? profileImageUrl = freezed,Object? genres = null,Object? careerLevel = freezed,Object? region = freezed,Object? intro = null,Object? isMyBand = null,Object? amLeader = null,Object? inviteCode = freezed,Object? media = null,Object? concerts = null,Object? members = null,Object? snsLinks = null,}) {
  return _then(_BandProfile(
bandId: null == bandId ? _self.bandId : bandId // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,genres: null == genres ? _self._genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,careerLevel: freezed == careerLevel ? _self.careerLevel : careerLevel // ignore: cast_nullable_to_non_nullable
as String?,region: freezed == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String?,intro: null == intro ? _self.intro : intro // ignore: cast_nullable_to_non_nullable
as String,isMyBand: null == isMyBand ? _self.isMyBand : isMyBand // ignore: cast_nullable_to_non_nullable
as bool,amLeader: null == amLeader ? _self.amLeader : amLeader // ignore: cast_nullable_to_non_nullable
as bool,inviteCode: freezed == inviteCode ? _self.inviteCode : inviteCode // ignore: cast_nullable_to_non_nullable
as String?,media: null == media ? _self._media : media // ignore: cast_nullable_to_non_nullable
as List<BandMedia>,concerts: null == concerts ? _self._concerts : concerts // ignore: cast_nullable_to_non_nullable
as List<BandConcert>,members: null == members ? _self._members : members // ignore: cast_nullable_to_non_nullable
as List<BandMember>,snsLinks: null == snsLinks ? _self._snsLinks : snsLinks // ignore: cast_nullable_to_non_nullable
as List<BandSnsLink>,
  ));
}


}

/// @nodoc
mixin _$BandMedia {





@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BandMedia);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
    return 'BandMedia()';
}


}

/// @nodoc
class $BandMediaCopyWith<$Res>  {
$BandMediaCopyWith(BandMedia _, $Res Function(BandMedia) __);
}


/// Adds pattern-matching-related methods to [BandMedia].
extension BandMediaPatterns on BandMedia {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( BandPhoto value)?  photo,TResult Function( BandVideo value)?  video,required TResult orElse(),}){
final _that = this;
switch (_that) {
case BandPhoto() when photo != null:
return photo(_that);case BandVideo() when video != null:
return video(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( BandPhoto value)  photo,required TResult Function( BandVideo value)  video,}){
final _that = this;
switch (_that) {
case BandPhoto():
return photo(_that);case BandVideo():
return video(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( BandPhoto value)?  photo,TResult? Function( BandVideo value)?  video,}){
final _that = this;
switch (_that) {
case BandPhoto() when photo != null:
return photo(_that);case BandVideo() when video != null:
return video(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function( String imageUrl)?  photo,TResult Function( String url,  String? thumbnailUrl)?  video,required TResult orElse(),}) {final _that = this;
switch (_that) {
case BandPhoto() when photo != null:
return photo(_that.imageUrl);case BandVideo() when video != null:
return video(_that.url,_that.thumbnailUrl);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function( String imageUrl)  photo,required TResult Function( String url,  String? thumbnailUrl)  video,}) {final _that = this;
switch (_that) {
case BandPhoto():
return photo(_that.imageUrl);case BandVideo():
return video(_that.url,_that.thumbnailUrl);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function( String imageUrl)?  photo,TResult? Function( String url,  String? thumbnailUrl)?  video,}) {final _that = this;
switch (_that) {
case BandPhoto() when photo != null:
return photo(_that.imageUrl);case BandVideo() when video != null:
return video(_that.url,_that.thumbnailUrl);case _:
  return null;

}
}

}

/// @nodoc


class BandPhoto implements BandMedia {
  const BandPhoto({required this.imageUrl});
  

 final  String imageUrl;

/// Create a copy of BandMedia
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandPhotoCopyWith<BandPhoto> get copyWith => _$BandPhotoCopyWithImpl<BandPhoto>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BandPhoto&&(identical(other.imageUrl, imageUrl) || other.imageUrl == imageUrl));
}


@override
int get hashCode {
    return Object.hash(runtimeType,imageUrl);
}

@override
String toString() {
    return 'BandMedia.photo(imageUrl: $imageUrl)';
}


}

/// @nodoc
abstract mixin class $BandPhotoCopyWith<$Res> implements $BandMediaCopyWith<$Res> {
  factory $BandPhotoCopyWith(BandPhoto value, $Res Function(BandPhoto) _then) = _$BandPhotoCopyWithImpl;
@useResult
$Res call({
 String imageUrl
});




}
/// @nodoc
class _$BandPhotoCopyWithImpl<$Res>
    implements $BandPhotoCopyWith<$Res> {
  _$BandPhotoCopyWithImpl(this._self, this._then);

  final BandPhoto _self;
  final $Res Function(BandPhoto) _then;

/// Create a copy of BandMedia
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? imageUrl = null,}) {
  return _then(BandPhoto(
imageUrl: null == imageUrl ? _self.imageUrl : imageUrl // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

/// @nodoc


class BandVideo implements BandMedia {
  const BandVideo({required this.url, this.thumbnailUrl});
  

 final  String url;
 final  String? thumbnailUrl;

/// Create a copy of BandMedia
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandVideoCopyWith<BandVideo> get copyWith => _$BandVideoCopyWithImpl<BandVideo>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is BandVideo&&(identical(other.url, url) || other.url == url)&&(identical(other.thumbnailUrl, thumbnailUrl) || other.thumbnailUrl == thumbnailUrl));
}


@override
int get hashCode {
    return Object.hash(runtimeType,url,thumbnailUrl);
}

@override
String toString() {
    return 'BandMedia.video(url: $url, thumbnailUrl: $thumbnailUrl)';
}


}

/// @nodoc
abstract mixin class $BandVideoCopyWith<$Res> implements $BandMediaCopyWith<$Res> {
  factory $BandVideoCopyWith(BandVideo value, $Res Function(BandVideo) _then) = _$BandVideoCopyWithImpl;
@useResult
$Res call({
 String url, String? thumbnailUrl
});




}
/// @nodoc
class _$BandVideoCopyWithImpl<$Res>
    implements $BandVideoCopyWith<$Res> {
  _$BandVideoCopyWithImpl(this._self, this._then);

  final BandVideo _self;
  final $Res Function(BandVideo) _then;

/// Create a copy of BandMedia
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? url = null,Object? thumbnailUrl = freezed,}) {
  return _then(BandVideo(
url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,thumbnailUrl: freezed == thumbnailUrl ? _self.thumbnailUrl : thumbnailUrl // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$BandConcert {

 int get concertId; String get title; String? get posterImageUrl; String? get performDate; String? get startTime; String? get region;/// 공연에 참여하는 팀 수 (`· 3팀`). 모르면 숨긴다.
 int? get teamCount;/// 이 밴드가 주최 팀인지 (`주최` 배지).
 bool get isHost; BandConcertTicketStatus get ticketStatus;
/// Create a copy of BandConcert
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandConcertCopyWith<BandConcert> get copyWith => _$BandConcertCopyWithImpl<BandConcert>(this as BandConcert, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandConcert;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandConcert&&(identical(other.concertId, _this.concertId) || other.concertId == _this.concertId)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.posterImageUrl, _this.posterImageUrl) || other.posterImageUrl == _this.posterImageUrl)&&(identical(other.performDate, _this.performDate) || other.performDate == _this.performDate)&&(identical(other.startTime, _this.startTime) || other.startTime == _this.startTime)&&(identical(other.region, _this.region) || other.region == _this.region)&&(identical(other.teamCount, _this.teamCount) || other.teamCount == _this.teamCount)&&(identical(other.isHost, _this.isHost) || other.isHost == _this.isHost)&&(identical(other.ticketStatus, _this.ticketStatus) || other.ticketStatus == _this.ticketStatus));
}


@override
int get hashCode {
  final _this = this as BandConcert;
  return Object.hash(runtimeType,_this.concertId,_this.title,_this.posterImageUrl,_this.performDate,_this.startTime,_this.region,_this.teamCount,_this.isHost,_this.ticketStatus);
}

@override
String toString() {
  final _this = this as BandConcert;
  return 'BandConcert(concertId: ${_this.concertId}, title: ${_this.title}, posterImageUrl: ${_this.posterImageUrl}, performDate: ${_this.performDate}, startTime: ${_this.startTime}, region: ${_this.region}, teamCount: ${_this.teamCount}, isHost: ${_this.isHost}, ticketStatus: ${_this.ticketStatus})';
}


}

/// @nodoc
abstract mixin class $BandConcertCopyWith<$Res>  {
  factory $BandConcertCopyWith(BandConcert value, $Res Function(BandConcert) _then) = _$BandConcertCopyWithImpl;
@useResult
$Res call({
 int concertId, String title, String? posterImageUrl, String? performDate, String? startTime, String? region, int? teamCount, bool isHost, BandConcertTicketStatus ticketStatus
});




}
/// @nodoc
class _$BandConcertCopyWithImpl<$Res>
    implements $BandConcertCopyWith<$Res> {
  _$BandConcertCopyWithImpl(this._self, this._then);

  final BandConcert _self;
  final $Res Function(BandConcert) _then;

/// Create a copy of BandConcert
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? concertId = null,Object? title = null,Object? posterImageUrl = freezed,Object? performDate = freezed,Object? startTime = freezed,Object? region = freezed,Object? teamCount = freezed,Object? isHost = null,Object? ticketStatus = null,}) {
  return _then(BandConcert(
concertId: null == concertId ? _self.concertId : concertId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,posterImageUrl: freezed == posterImageUrl ? _self.posterImageUrl : posterImageUrl // ignore: cast_nullable_to_non_nullable
as String?,performDate: freezed == performDate ? _self.performDate : performDate // ignore: cast_nullable_to_non_nullable
as String?,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,region: freezed == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String?,teamCount: freezed == teamCount ? _self.teamCount : teamCount // ignore: cast_nullable_to_non_nullable
as int?,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,ticketStatus: null == ticketStatus ? _self.ticketStatus : ticketStatus // ignore: cast_nullable_to_non_nullable
as BandConcertTicketStatus,
  ));
}

}


/// Adds pattern-matching-related methods to [BandConcert].
extension BandConcertPatterns on BandConcert {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandConcert value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandConcert() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandConcert value)  $default,){
final _that = this;
switch (_that) {
case _BandConcert():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandConcert value)?  $default,){
final _that = this;
switch (_that) {
case _BandConcert() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int concertId,  String title,  String? posterImageUrl,  String? performDate,  String? startTime,  String? region,  int? teamCount,  bool isHost,  BandConcertTicketStatus ticketStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandConcert() when $default != null:
return $default(_that.concertId,_that.title,_that.posterImageUrl,_that.performDate,_that.startTime,_that.region,_that.teamCount,_that.isHost,_that.ticketStatus);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int concertId,  String title,  String? posterImageUrl,  String? performDate,  String? startTime,  String? region,  int? teamCount,  bool isHost,  BandConcertTicketStatus ticketStatus)  $default,) {final _that = this;
switch (_that) {
case _BandConcert():
return $default(_that.concertId,_that.title,_that.posterImageUrl,_that.performDate,_that.startTime,_that.region,_that.teamCount,_that.isHost,_that.ticketStatus);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int concertId,  String title,  String? posterImageUrl,  String? performDate,  String? startTime,  String? region,  int? teamCount,  bool isHost,  BandConcertTicketStatus ticketStatus)?  $default,) {final _that = this;
switch (_that) {
case _BandConcert() when $default != null:
return $default(_that.concertId,_that.title,_that.posterImageUrl,_that.performDate,_that.startTime,_that.region,_that.teamCount,_that.isHost,_that.ticketStatus);case _:
  return null;

}
}

}

/// @nodoc


class _BandConcert implements BandConcert {
  const _BandConcert({required this.concertId, required this.title, this.posterImageUrl, this.performDate, this.startTime, this.region, this.teamCount, required this.isHost, required this.ticketStatus});
  

@override final  int concertId;
@override final  String title;
@override final  String? posterImageUrl;
@override final  String? performDate;
@override final  String? startTime;
@override final  String? region;
/// 공연에 참여하는 팀 수 (`· 3팀`). 모르면 숨긴다.
@override final  int? teamCount;
/// 이 밴드가 주최 팀인지 (`주최` 배지).
@override final  bool isHost;
@override final  BandConcertTicketStatus ticketStatus;

/// Create a copy of BandConcert
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandConcertCopyWith<_BandConcert> get copyWith => __$BandConcertCopyWithImpl<_BandConcert>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandConcert&&(identical(other.concertId, concertId) || other.concertId == concertId)&&(identical(other.title, title) || other.title == title)&&(identical(other.posterImageUrl, posterImageUrl) || other.posterImageUrl == posterImageUrl)&&(identical(other.performDate, performDate) || other.performDate == performDate)&&(identical(other.startTime, startTime) || other.startTime == startTime)&&(identical(other.region, region) || other.region == region)&&(identical(other.teamCount, teamCount) || other.teamCount == teamCount)&&(identical(other.isHost, isHost) || other.isHost == isHost)&&(identical(other.ticketStatus, ticketStatus) || other.ticketStatus == ticketStatus));
}


@override
int get hashCode {
    return Object.hash(runtimeType,concertId,title,posterImageUrl,performDate,startTime,region,teamCount,isHost,ticketStatus);
}

@override
String toString() {
    return 'BandConcert(concertId: $concertId, title: $title, posterImageUrl: $posterImageUrl, performDate: $performDate, startTime: $startTime, region: $region, teamCount: $teamCount, isHost: $isHost, ticketStatus: $ticketStatus)';
}


}

/// @nodoc
abstract mixin class _$BandConcertCopyWith<$Res> implements $BandConcertCopyWith<$Res> {
  factory _$BandConcertCopyWith(_BandConcert value, $Res Function(_BandConcert) _then) = __$BandConcertCopyWithImpl;
@override @useResult
$Res call({
 int concertId, String title, String? posterImageUrl, String? performDate, String? startTime, String? region, int? teamCount, bool isHost, BandConcertTicketStatus ticketStatus
});




}
/// @nodoc
class __$BandConcertCopyWithImpl<$Res>
    implements _$BandConcertCopyWith<$Res> {
  __$BandConcertCopyWithImpl(this._self, this._then);

  final _BandConcert _self;
  final $Res Function(_BandConcert) _then;

/// Create a copy of BandConcert
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? concertId = null,Object? title = null,Object? posterImageUrl = freezed,Object? performDate = freezed,Object? startTime = freezed,Object? region = freezed,Object? teamCount = freezed,Object? isHost = null,Object? ticketStatus = null,}) {
  return _then(_BandConcert(
concertId: null == concertId ? _self.concertId : concertId // ignore: cast_nullable_to_non_nullable
as int,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,posterImageUrl: freezed == posterImageUrl ? _self.posterImageUrl : posterImageUrl // ignore: cast_nullable_to_non_nullable
as String?,performDate: freezed == performDate ? _self.performDate : performDate // ignore: cast_nullable_to_non_nullable
as String?,startTime: freezed == startTime ? _self.startTime : startTime // ignore: cast_nullable_to_non_nullable
as String?,region: freezed == region ? _self.region : region // ignore: cast_nullable_to_non_nullable
as String?,teamCount: freezed == teamCount ? _self.teamCount : teamCount // ignore: cast_nullable_to_non_nullable
as int?,isHost: null == isHost ? _self.isHost : isHost // ignore: cast_nullable_to_non_nullable
as bool,ticketStatus: null == ticketStatus ? _self.ticketStatus : ticketStatus // ignore: cast_nullable_to_non_nullable
as BandConcertTicketStatus,
  ));
}


}

/// @nodoc
mixin _$BandMember {

 int get userId; String get nickname; String? get profileImageUrl; List<String> get positions;/// 대표자 배지.
 bool get isLeader;
/// Create a copy of BandMember
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandMemberCopyWith<BandMember> get copyWith => _$BandMemberCopyWithImpl<BandMember>(this as BandMember, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandMember;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandMember&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.nickname, _this.nickname) || other.nickname == _this.nickname)&&(identical(other.profileImageUrl, _this.profileImageUrl) || other.profileImageUrl == _this.profileImageUrl)&&const DeepCollectionEquality().equals(other.positions, _this.positions)&&(identical(other.isLeader, _this.isLeader) || other.isLeader == _this.isLeader));
}


@override
int get hashCode {
  final _this = this as BandMember;
  return Object.hash(runtimeType,_this.userId,_this.nickname,_this.profileImageUrl,const DeepCollectionEquality().hash(_this.positions),_this.isLeader);
}

@override
String toString() {
  final _this = this as BandMember;
  return 'BandMember(userId: ${_this.userId}, nickname: ${_this.nickname}, profileImageUrl: ${_this.profileImageUrl}, positions: ${_this.positions}, isLeader: ${_this.isLeader})';
}


}

/// @nodoc
abstract mixin class $BandMemberCopyWith<$Res>  {
  factory $BandMemberCopyWith(BandMember value, $Res Function(BandMember) _then) = _$BandMemberCopyWithImpl;
@useResult
$Res call({
 int userId, String nickname, String? profileImageUrl, List<String> positions, bool isLeader
});




}
/// @nodoc
class _$BandMemberCopyWithImpl<$Res>
    implements $BandMemberCopyWith<$Res> {
  _$BandMemberCopyWithImpl(this._self, this._then);

  final BandMember _self;
  final $Res Function(BandMember) _then;

/// Create a copy of BandMember
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? userId = null,Object? nickname = null,Object? profileImageUrl = freezed,Object? positions = null,Object? isLeader = null,}) {
  return _then(BandMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as int,nickname: null == nickname ? _self.nickname : nickname // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,positions: null == positions ? _self.positions : positions // ignore: cast_nullable_to_non_nullable
as List<String>,isLeader: null == isLeader ? _self.isLeader : isLeader // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [BandMember].
extension BandMemberPatterns on BandMember {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandMember value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandMember() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandMember value)  $default,){
final _that = this;
switch (_that) {
case _BandMember():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandMember value)?  $default,){
final _that = this;
switch (_that) {
case _BandMember() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int userId,  String nickname,  String? profileImageUrl,  List<String> positions,  bool isLeader)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandMember() when $default != null:
return $default(_that.userId,_that.nickname,_that.profileImageUrl,_that.positions,_that.isLeader);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int userId,  String nickname,  String? profileImageUrl,  List<String> positions,  bool isLeader)  $default,) {final _that = this;
switch (_that) {
case _BandMember():
return $default(_that.userId,_that.nickname,_that.profileImageUrl,_that.positions,_that.isLeader);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int userId,  String nickname,  String? profileImageUrl,  List<String> positions,  bool isLeader)?  $default,) {final _that = this;
switch (_that) {
case _BandMember() when $default != null:
return $default(_that.userId,_that.nickname,_that.profileImageUrl,_that.positions,_that.isLeader);case _:
  return null;

}
}

}

/// @nodoc


class _BandMember implements BandMember {
  const _BandMember({required this.userId, required this.nickname, this.profileImageUrl,  List<String> positions = const <String>[], required this.isLeader}): _positions = positions;
  

@override final  int userId;
@override final  String nickname;
@override final  String? profileImageUrl;
 final  List<String> _positions;
@override@JsonKey() List<String> get positions {
  if (_positions is EqualUnmodifiableListView) return _positions;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_positions);
}

/// 대표자 배지.
@override final  bool isLeader;

/// Create a copy of BandMember
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandMemberCopyWith<_BandMember> get copyWith => __$BandMemberCopyWithImpl<_BandMember>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandMember&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.nickname, nickname) || other.nickname == nickname)&&(identical(other.profileImageUrl, profileImageUrl) || other.profileImageUrl == profileImageUrl)&&const DeepCollectionEquality().equals(other.positions, _positions)&&(identical(other.isLeader, isLeader) || other.isLeader == isLeader));
}


@override
int get hashCode {
    return Object.hash(runtimeType,userId,nickname,profileImageUrl,const DeepCollectionEquality().hash(_positions),isLeader);
}

@override
String toString() {
    return 'BandMember(userId: $userId, nickname: $nickname, profileImageUrl: $profileImageUrl, positions: $positions, isLeader: $isLeader)';
}


}

/// @nodoc
abstract mixin class _$BandMemberCopyWith<$Res> implements $BandMemberCopyWith<$Res> {
  factory _$BandMemberCopyWith(_BandMember value, $Res Function(_BandMember) _then) = __$BandMemberCopyWithImpl;
@override @useResult
$Res call({
 int userId, String nickname, String? profileImageUrl, List<String> positions, bool isLeader
});




}
/// @nodoc
class __$BandMemberCopyWithImpl<$Res>
    implements _$BandMemberCopyWith<$Res> {
  __$BandMemberCopyWithImpl(this._self, this._then);

  final _BandMember _self;
  final $Res Function(_BandMember) _then;

/// Create a copy of BandMember
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? userId = null,Object? nickname = null,Object? profileImageUrl = freezed,Object? positions = null,Object? isLeader = null,}) {
  return _then(_BandMember(
userId: null == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as int,nickname: null == nickname ? _self.nickname : nickname // ignore: cast_nullable_to_non_nullable
as String,profileImageUrl: freezed == profileImageUrl ? _self.profileImageUrl : profileImageUrl // ignore: cast_nullable_to_non_nullable
as String?,positions: null == positions ? _self._positions : positions // ignore: cast_nullable_to_non_nullable
as List<String>,isLeader: null == isLeader ? _self.isLeader : isLeader // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

/// @nodoc
mixin _$BandSnsLink {

 String get label; String get url;
/// Create a copy of BandSnsLink
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BandSnsLinkCopyWith<BandSnsLink> get copyWith => _$BandSnsLinkCopyWithImpl<BandSnsLink>(this as BandSnsLink, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as BandSnsLink;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BandSnsLink&&(identical(other.label, _this.label) || other.label == _this.label)&&(identical(other.url, _this.url) || other.url == _this.url));
}


@override
int get hashCode {
  final _this = this as BandSnsLink;
  return Object.hash(runtimeType,_this.label,_this.url);
}

@override
String toString() {
  final _this = this as BandSnsLink;
  return 'BandSnsLink(label: ${_this.label}, url: ${_this.url})';
}


}

/// @nodoc
abstract mixin class $BandSnsLinkCopyWith<$Res>  {
  factory $BandSnsLinkCopyWith(BandSnsLink value, $Res Function(BandSnsLink) _then) = _$BandSnsLinkCopyWithImpl;
@useResult
$Res call({
 String label, String url
});




}
/// @nodoc
class _$BandSnsLinkCopyWithImpl<$Res>
    implements $BandSnsLinkCopyWith<$Res> {
  _$BandSnsLinkCopyWithImpl(this._self, this._then);

  final BandSnsLink _self;
  final $Res Function(BandSnsLink) _then;

/// Create a copy of BandSnsLink
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? label = null,Object? url = null,}) {
  return _then(BandSnsLink(
label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BandSnsLink].
extension BandSnsLinkPatterns on BandSnsLink {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BandSnsLink value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BandSnsLink() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BandSnsLink value)  $default,){
final _that = this;
switch (_that) {
case _BandSnsLink():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BandSnsLink value)?  $default,){
final _that = this;
switch (_that) {
case _BandSnsLink() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String label,  String url)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BandSnsLink() when $default != null:
return $default(_that.label,_that.url);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String label,  String url)  $default,) {final _that = this;
switch (_that) {
case _BandSnsLink():
return $default(_that.label,_that.url);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String label,  String url)?  $default,) {final _that = this;
switch (_that) {
case _BandSnsLink() when $default != null:
return $default(_that.label,_that.url);case _:
  return null;

}
}

}

/// @nodoc


class _BandSnsLink implements BandSnsLink {
  const _BandSnsLink({required this.label, required this.url});
  

@override final  String label;
@override final  String url;

/// Create a copy of BandSnsLink
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BandSnsLinkCopyWith<_BandSnsLink> get copyWith => __$BandSnsLinkCopyWithImpl<_BandSnsLink>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _BandSnsLink&&(identical(other.label, label) || other.label == label)&&(identical(other.url, url) || other.url == url));
}


@override
int get hashCode {
    return Object.hash(runtimeType,label,url);
}

@override
String toString() {
    return 'BandSnsLink(label: $label, url: $url)';
}


}

/// @nodoc
abstract mixin class _$BandSnsLinkCopyWith<$Res> implements $BandSnsLinkCopyWith<$Res> {
  factory _$BandSnsLinkCopyWith(_BandSnsLink value, $Res Function(_BandSnsLink) _then) = __$BandSnsLinkCopyWithImpl;
@override @useResult
$Res call({
 String label, String url
});




}
/// @nodoc
class __$BandSnsLinkCopyWithImpl<$Res>
    implements _$BandSnsLinkCopyWith<$Res> {
  __$BandSnsLinkCopyWithImpl(this._self, this._then);

  final _BandSnsLink _self;
  final $Res Function(_BandSnsLink) _then;

/// Create a copy of BandSnsLink
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? label = null,Object? url = null,}) {
  return _then(_BandSnsLink(
label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on

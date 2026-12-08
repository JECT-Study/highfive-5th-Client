// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'feed_write_request_dto.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

Map<String, dynamic> _$FeedWriteRequestDtoToJson(
  FeedWriteRequestDto instance,
) => <String, dynamic>{
  'isNotice': instance.isNotice,
  'visibility': instance.visibility,
  'bandIds': ?instance.bandIds,
  'title': instance.title,
  'body': instance.body,
  'imageFileKeys': instance.imageFileKeys,
  'attachments': instance.attachments.map((e) => e.toJson()).toList(),
  'linkUrls': instance.linkUrls,
};

Map<String, dynamic> _$FeedAttachmentRequestDtoToJson(
  FeedAttachmentRequestDto instance,
) => <String, dynamic>{
  'fileKey': instance.fileKey,
  'fileName': instance.fileName,
};

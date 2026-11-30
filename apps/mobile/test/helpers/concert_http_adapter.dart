import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// Dio의 JSON 변환은 실제로 실행하고 HTTP 경계에서만 응답을 대체한다.
class ConcertHttpAdapter implements HttpClientAdapter {
  ConcertHttpAdapter(this.respond);

  final ResponseBody Function(RequestOptions request) respond;
  final requests = <RequestOptions>[];
  final bodies = <Object?>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final body = requestStream == null
        ? ''
        : await utf8.decoder.bind(requestStream).join();
    bodies.add(body.isEmpty ? null : jsonDecode(body));
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody concertResponse(
  Map<String, Object?>? data, {
  int status = 200,
  String code = 'COMMON_000',
}) => ResponseBody.fromString(
  jsonEncode({'status': status, 'code': code, 'message': '', 'data': data}),
  status,
  headers: {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  },
);

/// Swagger의 data 형태. 과거 fake의 공연 12/version 3과 다른 값으로 둔다.
Map<String, Object?> concertData({
  String status = 'PREPARING',
  int version = 17,
}) => {
  'concertId': 84,
  'title': '공연 원본',
  'genres': ['ROCK', 'INDIE'],
  'recruitTeamCount': 4,
  'performDate': null,
  'startTime': null,
  'endTime': null,
  'place': null,
  'address': null,
  'region': 'SEOUL',
  'rentalFee': null,
  'posterImageUrl': 'https://images.example/poster.png',
  'status': status,
  'hostBandId': 9,
  'myBandIds': [9, 21],
  'myPermissions': {'isHostLeader': false, 'isTeamLeader': true},
  'recruitment': null,
  'version': version,
  'updatedAt': '2026-11-29T14:02:00',
};

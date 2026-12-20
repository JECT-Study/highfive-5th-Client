import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/schedule_place_composition.dart';
import 'package:highfive/features/schedules/models/schedule_place.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  const place = SchedulePlace(
    name: 'https://untrusted.test/?private=place',
    address: '비공개 장소 문자열',
    latitude: 37.55,
    longitude: 126.92,
  );
  final calls = <MethodCall>[];
  setUp(calls.clear);
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  test('앱 열기가 거절되면 좌표만 담은 공식 웹 링크로 연다', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return calls.length == 2;
        });
    expect(await openSchedulePlace(place), isTrue);
    expect(calls.map((call) => call.method), ['launch', 'launch']);
    final urls = calls
        .map((call) => (call.arguments as Map)['url'] as String)
        .map(Uri.parse)
        .toList();
    expect(urls.first.scheme, 'kakaomap');
    expect(urls.first.host, 'look');
    expect(urls.first.queryParameters, {'p': '37.55,126.92'});
    expect(urls.last, Uri.parse('https://map.kakao.com/link/map/37.55,126.92'));
    expect(urls.every((url) => !url.toString().contains('untrusted')), isTrue);
  });

  test('OS 예외와 웹 실패는 false로 반환한다', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          if (calls.length == 1) throw PlatformException(code: 'unavailable');
          return false;
        });
    expect(await openSchedulePlace(place), isFalse);
    expect(calls, hasLength(2));
  });

  test('깨진 좌표는 OS 호출 없이 실패한다', () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return true;
        });
    expect(
      await openSchedulePlace(
        const SchedulePlace(
          name: '이름',
          address: '',
          latitude: double.nan,
          longitude: 126,
        ),
      ),
      isFalse,
    );
    expect(calls, isEmpty);
  });
}

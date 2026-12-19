import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/core/sdk/image_gallery.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('gal');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final png = Uint8List.fromList([137, 80, 78, 71]);
  const gallery = ImageGallery();
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('사진 추가를 거절하면 이미지 데이터를 쓰지 않는다', () async {
    final methods = <String>[];
    messenger.setMockMethodCallHandler(channel, (call) async {
      methods.add(call.method);
      expect((call.arguments as Map)['toAlbum'], isFalse);
      return false;
    });
    expect(await gallery.savePng(png, name: 'ticket'), ImageSaveResult.denied);
    expect(methods, ['requestAccess']);
  });

  for (final (code, result) in [
    (null, ImageSaveResult.saved),
    ('NOT_ENOUGH_SPACE', ImageSaveResult.storageFull),
    ('ACCESS_DENIED', ImageSaveResult.denied),
    ('UNEXPECTED', ImageSaveResult.failed),
  ]) {
    test('사진 추가만 요청하고 저장 결과 $result를 반환한다', () async {
      final writes = <MethodCall>[];
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'requestAccess') {
          expect((call.arguments as Map)['toAlbum'], isFalse);
          return true;
        }
        writes.add(call);
        if (code != null) throw PlatformException(code: code);
        return null;
      });
      expect(await gallery.savePng(png, name: 'ticket'), result);
      expect(writes.single.method, 'putImageBytes');
      final arguments = writes.single.arguments as Map;
      expect(arguments['album'], isNull);
      expect(arguments['name'], 'ticket');
      expect(arguments['bytes'], orderedEquals(png));
    });
  }
}

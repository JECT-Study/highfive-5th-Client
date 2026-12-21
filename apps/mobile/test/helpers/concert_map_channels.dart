import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kakao_map_sdk/kakao_map_sdk.dart';

/// 실제 지도 위젯을 실행하되 SDK 초기화와 네이티브 채널 경계만 대체한다.
class ConcertMapChannels {
  ConcertMapChannels(
    WidgetTester tester, {
    Future<void> Function(int id, String method)? onPlayback,
    Future<void> Function()? onPin,
  }) {
    final messenger = tester.binding.defaultBinaryMessenger;
    final channels = <MethodChannel>[ChannelType.sdk.channel];
    messenger.setMockMethodCallHandler(channels.single, (call) async {
      sdkCalls.add(call.method);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      call,
    ) async {
      platformCalls.add(call.method);
      if (call.method == 'create') {
        final id = call.arguments['id'] as int;
        views.add(id);
        final view = ChannelType.view.channelWithId(id);
        final overlay = ChannelType.overlay.channelWithId(id);
        channels.addAll([view, overlay]);
        messenger.setMockMethodCallHandler(view, (call) async {
          mapCalls.add(call.method);
          if (call.method == 'pause' || call.method == 'resume') {
            await onPlayback?.call(id, call.method);
            return null;
          }
          return switch (call.method) {
            'getBuildingHeightScale' => 1.0,
            'setEventHandler' => null,
            _ => throw MissingPluginException(call.method),
          };
        });
        messenger.setMockMethodCallHandler(overlay, (call) async {
          mapCalls.add(call.method);
          if (call.method == 'addPoi') await onPin?.call();
          return switch (call.method) {
            'addPoiStyle' => 'test-style',
            'addPoi' => 'test-poi',
            _ => throw MissingPluginException(call.method),
          };
        });
        return defaultTargetPlatform == TargetPlatform.android ? 42 : null;
      }
      if (call.method == 'resize') {
        return {
          'width': call.arguments['width'],
          'height': call.arguments['height'],
        };
      }
      return null;
    });
    addTearDown(() {
      for (final channel in channels) {
        messenger.setMockMethodCallHandler(channel, null);
      }
      messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    });
  }

  final sdkCalls = <String>[];
  final views = <int>[];
  final mapCalls = <String>[];
  final platformCalls = <String>[];
  var readyReplies = 0;

  int get pins => mapCalls.where((call) => call == 'addPoi').length;
  int get styles => mapCalls.where((call) => call == 'addPoiStyle').length;

  void signalReady({int? id}) => signal('onMapReady', id: id);

  void signal(String method, {int? id}) {
    const codec = StandardMethodCodec();
    ui.channelBuffers.push(
      ChannelType.view.channelWithId(id ?? views.single).name,
      codec.encodeMethodCall(MethodCall(method)),
      (response) {
        codec.decodeEnvelope(response!);
        if (method == 'onMapReady') readyReplies++;
      },
    );
  }
}

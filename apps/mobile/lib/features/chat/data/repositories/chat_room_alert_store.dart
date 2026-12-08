import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 이 기기에서 음소거한 방 ID만 보관한다. 계정·환경별 값을 분리한다.
class ChatRoomAlertStore {
  ChatRoomAlertStore(this._storage, this._environment);

  final FlutterSecureStorage _storage;
  final String _environment;
  Future<void> _pending = Future.value();

  String _key(String userId) => 'chat.roomAlerts.$_environment.$userId';

  // 같은 계정으로 다시 로그인해도 이전 쓰기·삭제를 앞지르지 않는다.
  Future<T> _ordered<T>(Future<T> Function() operation) {
    final result = _pending.then((_) => operation());
    _pending = result.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return result;
  }

  Future<Set<String>> _read(String userId) async {
    final raw = await _storage.read(key: _key(userId));
    if (raw == null) return const {};
    final decoded = jsonDecode(raw);
    if (decoded is! List || !decoded.every((value) => value is String)) {
      throw const FormatException('방 알림 설정을 읽을 수 없어요.');
    }
    return Set.unmodifiable(decoded.cast<String>());
  }

  Future<Set<String>> read(String userId) => _ordered(() => _read(userId));

  Future<Set<String>> setMuted(
    String userId,
    Set<String> roomIds,
    bool muted, {
    required bool Function() isCurrent,
  }) => _ordered(() async {
    final current = await _read(userId);
    if (!isCurrent()) throw StateError('로그인 계정이 바뀌었어요.');
    final next = muted ? current.union(roomIds) : current.difference(roomIds);
    if (current.length != next.length) {
      if (next.isEmpty) {
        await _storage.delete(key: _key(userId));
      } else {
        await _storage.write(
          key: _key(userId),
          value: jsonEncode(next.toList()),
        );
      }
    }
    return Set.unmodifiable(next);
  });

  Future<void> clear(String userId) =>
      _ordered(() => _storage.delete(key: _key(userId)));
}

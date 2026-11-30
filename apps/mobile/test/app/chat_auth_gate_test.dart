import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:highfive/app/router.dart';
import 'package:highfive/app/routes.dart';
import 'package:highfive/features/auth/models/next_step.dart';
import 'package:highfive/features/auth/models/session.dart';

void main() {
  for (final location in [AppRoutes.chat, AppRoutes.chatRoomOf('room')]) {
    test('수신함·방 직접 진입은 복원 대기·로그아웃·약관 gate를 따른다: $location', () {
      expect(
        sessionRedirect(const AsyncLoading<Session?>(), location),
        AppRoutes.splash,
      );
      expect(
        sessionRedirect(const AsyncData<Session?>(null), location),
        AppRoutes.login,
      );
      expect(
        sessionRedirect(
          const AsyncData<Session?>(
            Session(accessToken: 'synthetic', nextStep: NextStep.terms),
          ),
          location,
        ),
        AppRoutes.login,
      );
      expect(
        sessionRedirect(
          const AsyncData<Session?>(Session(accessToken: 'synthetic')),
          location,
        ),
        isNull,
      );
    });
  }
}

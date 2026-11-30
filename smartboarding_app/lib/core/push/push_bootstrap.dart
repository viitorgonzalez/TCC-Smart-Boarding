import 'package:flutter/foundation.dart';

import 'push_service.dart';

/// Sobe o push se o Firebase subir; qualquer falha (sem `google-services.json`,
/// sem Play Services) cai no [NoopPushService] e o app abre normalmente.
Future<PushService> startPush({
  required Future<void> Function() initializeApp,
  required PushService Function() firebase,
}) async {
  try {
    await initializeApp();
    final push = firebase();
    await push.start();
    return push;
  } catch (e) {
    debugPrint('Push desativado: $e');
    return const NoopPushService();
  }
}

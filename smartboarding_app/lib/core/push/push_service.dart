/// Push no aparelho (seção 2.7 da monografia). O app só fala com esta
/// interface: com o Firebase configurado, a implementação é a
/// `FirebasePushService`; sem ele (build sem `google-services.json`), a
/// [NoopPushService], e o resto do app segue igual (RNF06).
abstract class PushService {
  /// Prepara o recebimento com o app aberto (notificação local).
  Future<void> start();

  /// Pede a permissão de notificação (caixa do próprio Android 13+).
  Future<void> requestPermission();

  /// Token deste aparelho no FCM, ou `null` se não houver.
  Future<String?> token();

  /// Novo token quando o FCM troca o deste aparelho.
  Stream<String> get onTokenRefresh;
}

class NoopPushService implements PushService {
  const NoopPushService();

  @override
  Future<void> start() async {}

  @override
  Future<void> requestPermission() async {}

  @override
  Future<String?> token() async => null;

  @override
  Stream<String> get onTokenRefresh => const Stream.empty();
}

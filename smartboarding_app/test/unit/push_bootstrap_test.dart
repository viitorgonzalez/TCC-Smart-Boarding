import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/core/push/push_bootstrap.dart';
import 'package:smartboarding_app/core/push/push_service.dart';

class _PushDeTeste extends NoopPushService {
  bool iniciado = false;

  @override
  Future<void> start() async => iniciado = true;
}

void main() {
  // RNF06: sem google-services.json o initializeApp falha, e o app segue sem push.
  // Caso 'semFirebaseUsaNoopESegue' do teste 'push escolhe o serviço conforme o Firebase'.
  Future<void> semFirebaseUsaNoopESegue() async {
    final push = await startPush(
      initializeApp: () async => throw Exception('sem google-services.json'),
      firebase: () => fail('não deve montar o Firebase'),
    );

    expect(push, isA<NoopPushService>());
    expect(await push.token(), isNull);
  }

  // Caso 'comFirebaseUsaFirebasePushService' do teste 'push escolhe o serviço conforme o Firebase'.
  Future<void> comFirebaseUsaFirebasePushService() async {
    final firebase = _PushDeTeste();

    final push = await startPush(
      initializeApp: () async {},
      firebase: () => firebase,
    );

    expect(push, same(firebase));
    expect(firebase.iniciado, isTrue);
  }

  // Caso 'falha ao iniciar o push também cai no Noop' do teste 'push escolhe o serviço conforme o Firebase'.
  Future<void> falhaAoIniciarOPushTambemCaiNoNoop() async {
    final push = await startPush(
      initializeApp: () async {},
      firebase: () => throw StateError('canal'),
    );

    expect(push, isA<NoopPushService>());
  }

  // Caso 'NoopPushService não faz nada' do teste 'push escolhe o serviço conforme o Firebase'.
  Future<void> nooppushserviceNaoFazNada() async {
    const push = NoopPushService();
    await push.start();
    await push.requestPermission();
    expect(await push.token(), isNull);
    expect(await push.onTokenRefresh.isEmpty, isTrue);
  }

  test('push escolhe o serviço conforme o Firebase', () async {
    await semFirebaseUsaNoopESegue();
    await comFirebaseUsaFirebasePushService();
    await falhaAoIniciarOPushTambemCaiNoNoop();
    await nooppushserviceNaoFazNada();
  });
}

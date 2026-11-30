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
  test('semFirebaseUsaNoopESegue', () async {
    final push = await startPush(
      initializeApp: () async => throw Exception('sem google-services.json'),
      firebase: () => fail('não deve montar o Firebase'),
    );

    expect(push, isA<NoopPushService>());
    expect(await push.token(), isNull);
  });

  test('comFirebaseUsaFirebasePushService', () async {
    final firebase = _PushDeTeste();

    final push = await startPush(
      initializeApp: () async {},
      firebase: () => firebase,
    );

    expect(push, same(firebase));
    expect(firebase.iniciado, isTrue);
  });

  test('falha ao iniciar o push também cai no Noop', () async {
    final push = await startPush(
      initializeApp: () async {},
      firebase: () => throw StateError('canal'),
    );

    expect(push, isA<NoopPushService>());
  });

  test('NoopPushService não faz nada', () async {
    const push = NoopPushService();
    await push.start();
    await push.requestPermission();
    expect(await push.token(), isNull);
    expect(await push.onTokenRefresh.isEmpty, isTrue);
  });
}

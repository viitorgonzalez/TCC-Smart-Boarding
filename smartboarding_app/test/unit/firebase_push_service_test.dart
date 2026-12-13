import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smartboarding_app/core/push/firebase_push_service.dart';

class _Messaging extends Mock implements FirebaseMessaging {}

class _Local extends Mock implements FlutterLocalNotificationsPlugin {}

void main() {
  late _Messaging messaging;
  late _Local local;
  late StreamController<RemoteMessage> chegando;
  late FirebasePushService push;

  setUpAll(() {
    registerFallbackValue(const InitializationSettings());
    registerFallbackValue(const NotificationDetails());
  });

  void antesDeCadaCaso() {
    messaging = _Messaging();
    local = _Local();
    chegando = StreamController<RemoteMessage>();
    addTearDown(() {
      chegando.close();
    });
    when(
      () => local.initialize(settings: any(named: 'settings')),
    ).thenAnswer((_) async => true);
    when(
      () => local.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
      ),
    ).thenAnswer((_) async {});
    push = FirebasePushService(
      messaging: messaging,
      local: local,
      onMessage: chegando.stream,
    );
  }

  setUp(antesDeCadaCaso);

  // Seção 2.7: com o app aberto o Android não mostra o push sozinho; o app
  // mostra como notificação local, com o mesmo título e texto.
  // Caso 'mensagemEmPrimeiroPlanoViraNotificacaoLocal' do teste 'serviço de push do Firebase'.
  Future<void> mensagemEmPrimeiroPlanoViraNotificacaoLocal() async {
    await push.start();

    chegando.add(
      const RemoteMessage(
        notification: RemoteNotification(
          title: 'Trajeto iniciado',
          body: 'O ônibus saiu',
        ),
      ),
    );
    await pumpEventQueue();

    verify(
      () => local.show(
        id: any(named: 'id'),
        title: 'Trajeto iniciado',
        body: 'O ônibus saiu',
        notificationDetails: any(named: 'notificationDetails'),
      ),
    ).called(1);
  }

  // Caso 'mensagem sem notificação não mostra nada' do teste 'serviço de push do Firebase'.
  Future<void> mensagemSemNotificacaoNaoMostraNada() async {
    await push.start();

    chegando.add(const RemoteMessage(data: {'x': '1'}));
    await pumpEventQueue();

    verifyNever(
      () => local.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
      ),
    );
  }

  // Caso 'token, atualização e permissão vêm do FirebaseMessaging' do teste 'serviço de push do Firebase'.
  Future<void> tokenAtualizacaoEPermissaoVemDoFirebaseMessaging() async {
    final refresh = Stream.value('t2');
    // ignore: deprecated_member_use
    when(() => messaging.getToken()).thenAnswer((_) async => 't1');
    // ignore: deprecated_member_use
    when(() => messaging.onTokenRefresh).thenAnswer((_) => refresh);
    when(() => messaging.requestPermission()).thenAnswer(
      (_) async => const NotificationSettings(
        alert: AppleNotificationSetting.enabled,
        announcement: AppleNotificationSetting.notSupported,
        authorizationStatus: AuthorizationStatus.authorized,
        badge: AppleNotificationSetting.enabled,
        carPlay: AppleNotificationSetting.notSupported,
        lockScreen: AppleNotificationSetting.enabled,
        notificationCenter: AppleNotificationSetting.enabled,
        showPreviews: AppleShowPreviewSetting.always,
        timeSensitive: AppleNotificationSetting.notSupported,
        criticalAlert: AppleNotificationSetting.notSupported,
        sound: AppleNotificationSetting.enabled,
        providesAppNotificationSettings: AppleNotificationSetting.notSupported,
      ),
    );

    expect(await push.token(), 't1');
    expect(await push.onTokenRefresh.first, 't2');
    await push.requestPermission();
    verify(() => messaging.requestPermission()).called(1);
  }

  // Caso 'falha ao mostrar uma notificação não derruba as próximas' do teste 'serviço de push do Firebase'.
  Future<void> falhaAoMostrarUmaNotificacaoNaoDerrubaAsProximas() async {
    var chamadas = 0;
    when(
      () => local.show(
        id: any(named: 'id'),
        title: any(named: 'title'),
        body: any(named: 'body'),
        notificationDetails: any(named: 'notificationDetails'),
      ),
    ).thenAnswer((_) async {
      if (chamadas++ == 0) throw Exception('canal');
    });
    await push.start();

    const aviso = RemoteMessage(
      notification: RemoteNotification(title: 'A', body: 'B'),
    );
    chegando.add(aviso);
    chegando.add(aviso);
    await pumpEventQueue();

    expect(chamadas, 2);
  }

  test('serviço de push do Firebase', () async {
    await mensagemEmPrimeiroPlanoViraNotificacaoLocal();
    antesDeCadaCaso();
    await mensagemSemNotificacaoNaoMostraNada();
    antesDeCadaCaso();
    await tokenAtualizacaoEPermissaoVemDoFirebaseMessaging();
    antesDeCadaCaso();
    await falhaAoMostrarUmaNotificacaoNaoDerrubaAsProximas();
  });
}

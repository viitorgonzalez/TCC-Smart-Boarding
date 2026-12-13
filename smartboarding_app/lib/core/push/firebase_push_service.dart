import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'push_service.dart';

/// Canal dos avisos. O mesmo id vai no AndroidManifest como canal padrão do
/// FCM, para o push com o app em segundo plano ou fechado (que o próprio
/// Android mostra) cair no mesmo lugar do push com o app aberto.
const avisosChannel = AndroidNotificationChannel(
  'avisos',
  'Avisos',
  description: 'Lista, trajeto e avisos da rota',
  importance: Importance.high,
);

class FirebasePushService implements PushService {
  FirebasePushService({
    required FirebaseMessaging messaging,
    required FlutterLocalNotificationsPlugin local,
    required Stream<RemoteMessage> onMessage,
  }) : _messaging = messaging,
       _local = local,
       _onMessage = onMessage;

  final FirebaseMessaging _messaging;
  final FlutterLocalNotificationsPlugin _local;
  final Stream<RemoteMessage> _onMessage;
  int _proximoId = 0;

  @override
  Future<void> start() async {
    await _local.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    await _local
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.createNotificationChannel(avisosChannel);
    _onMessage.listen(_mostrar);
  }

  // Com o app aberto o Android não exibe o push sozinho.
  Future<void> _mostrar(RemoteMessage message) async {
    final n = message.notification;
    if (n == null) return;
    // O listen não espera este Future: erro aqui viraria exceção solta.
    try {
      await _show(n);
    } catch (e) {
      debugPrint('Falha ao mostrar o push com o app aberto: $e');
    }
  }

  Future<void> _show(RemoteNotification n) async {
    await _local.show(
      id: _proximoId++,
      title: n.title,
      body: n.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          avisosChannel.id,
          avisosChannel.name,
          channelDescription: avisosChannel.description,
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
    );
  }

  @override
  Future<void> requestPermission() async {
    await _messaging.requestPermission();
  }

  // A API envia com `Message.setToken` do Firebase Admin, que espera o token
  // de registro. O `register()`/`onRegistered` novo devolve o ID da instalação
  // (envio direto), outro tipo de destino; por isso fica o token, mesmo
  // marcado como obsoleto no firebase_messaging 17.
  @override
  // ignore: deprecated_member_use
  Future<String?> token() => _messaging.getToken();

  @override
  // ignore: deprecated_member_use
  Stream<String> get onTokenRefresh => _messaging.onTokenRefresh;
}

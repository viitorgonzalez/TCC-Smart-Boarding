import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../features/auth/models/auth_token.dart';
import '../../features/auth/services/auth_service.dart';
import '../../features/auth/services/google_auth_service.dart';
import '../../features/notifications/services/notification_service.dart';
import '../navigation/app_navigator.dart';
import '../push/push_service.dart';
import '../services/dio_client.dart';
import '../services/storage_service.dart';

enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthProvider extends ChangeNotifier {
  final _authService = AuthService();
  final _storage = StorageService();
  final GoogleAuthService _googleAuth;
  final PushService _push;
  final _notifications = NotificationService();

  AuthStatus _status = AuthStatus.unknown;
  AuthToken? _token;

  bool _encerrando = false;

  // Push: os envios de token vão em fila (o último emitido é o último gravado),
  // e cada logout abre uma nova "sessão de push" que invalida registros antigos.
  Future<void> _fila = Future.value();
  Future<void>? _registro;
  StreamSubscription<String>? _refresh;
  String? _ultimoToken;
  int _sessaoPush = 0;

  AuthProvider({
    PushService push = const NoopPushService(),
    GoogleAuthService? googleAuth,
  }) : _push = push,
       _googleAuth = googleAuth ?? GoogleAuthService() {
    DioClient.onUnauthorized = _sessaoExpirou;
  }

  AuthStatus get status => _status;
  AuthToken? get token => _token;
  bool get isAdmin => _token?.role == 'ADMIN';
  bool get isStudent => _token?.role == 'STUDENT';

  Future<void> init() async {
    final storedToken = await _storage.getToken();
    if (storedToken != null) {
      _token = AuthToken(
        token: storedToken,
        fullName: await _storage.getFullName() ?? '',
        role: await _storage.getRole() ?? '',
        email: await _storage.getEmail() ?? '',
      );
      _status = AuthStatus.authenticated;
      _registro = _registrarAparelho();
    } else {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    _token = await _authService.login(email, password);
    _status = AuthStatus.authenticated;
    _registro = _registrarAparelho();
    notifyListeners();
  }

  Future<void> signup({
    required String fullName,
    required String email,
    required String password,
  }) async {
    _token = await _authService.signup(
      fullName: fullName,
      email: email,
      password: password,
    );
    _status = AuthStatus.authenticated;
    _registro = _registrarAparelho();
    notifyListeners();
  }

  Future<bool> signInWithGoogle() async {
    final idToken = await _googleAuth.signIn();
    if (idToken == null) return false;
    _token = await _authService.signInWithGoogle(idToken);
    _status = AuthStatus.authenticated;
    _registro = _registrarAparelho();
    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    await _esquecerAparelho();
    await _googleAuth.signOut();
    await _authService.logout();
    _token = null;
    _status = AuthStatus.unauthenticated;
    notifyListeners();
  }

  /// Informa à API o token deste aparelho (seção 2.7). Falha aqui nunca
  /// atrapalha o login: sem token, o aluno só não recebe push.
  Future<void> _registrarAparelho() async {
    final sessao = _sessaoPush;
    try {
      await _push.requestPermission();
      if (sessao != _sessaoPush) return;
      // Ouve o refresh mesmo sem token agora: ele pode chegar depois.
      _refresh ??= _push.onTokenRefresh.listen(_enfileirar);
      final token = await _push.token();
      if (token == null || sessao != _sessaoPush) return;
      await _enfileirar(token);
    } catch (e) {
      debugPrint('Não foi possível registrar o aparelho para push: $e');
    }
  }

  Future<void> _enfileirar(String token) {
    _ultimoToken = token;
    return _fila = _fila.then((_) => _enviarToken(token));
  }

  Future<void> _enviarToken(String token) async {
    try {
      await _notifications.registerToken(token, _plataforma);
    } catch (e) {
      debugPrint('Falha ao registrar o token de push: $e');
    }
  }

  String get _plataforma =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  /// Antes de limpar a sessão (o DELETE ainda leva o Bearer): espera o registro
  /// em andamento terminar e pede ao servidor que esqueça este aparelho. Usa o
  /// último token emitido ou, sem nenhum nesta sessão, o atual do aparelho
  /// (uma sessão anterior pode tê-lo deixado registrado).
  Future<void> _esquecerAparelho() async {
    _sessaoPush++;
    await _refresh?.cancel();
    _refresh = null;
    await _registro;
    _registro = null;
    await _fila;
    var token = _ultimoToken;
    _ultimoToken = null;
    try {
      token ??= await _push.token();
      if (token != null) await _notifications.removeToken(token);
    } catch (e) {
      debugPrint('Falha ao remover o token de push: $e');
    }
  }

  Future<void> _sessaoExpirou() async {
    if (_encerrando || _status != AuthStatus.authenticated) return;
    _encerrando = true;
    try {
      await logout();
    } finally {
      _encerrando = false;
    }
    navigatorKey.currentState?.popUntil((r) => r.isFirst);
  }
}

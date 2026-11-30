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
  String? _tokenDoAparelho;
  StreamSubscription<String>? _refresh;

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
      unawaited(_registrarAparelho());
    } else {
      _status = AuthStatus.unauthenticated;
    }
    notifyListeners();
  }

  Future<void> login(String email, String password) async {
    _token = await _authService.login(email, password);
    _status = AuthStatus.authenticated;
    unawaited(_registrarAparelho());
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
    unawaited(_registrarAparelho());
    notifyListeners();
  }

  Future<bool> signInWithGoogle() async {
    final idToken = await _googleAuth.signIn();
    if (idToken == null) return false;
    _token = await _authService.signInWithGoogle(idToken);
    _status = AuthStatus.authenticated;
    unawaited(_registrarAparelho());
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
    try {
      await _push.requestPermission();
      final token = await _push.token();
      if (token == null) return;
      await _enviarToken(token);
      _refresh ??= _push.onTokenRefresh.listen(
        (novo) => unawaited(_enviarToken(novo)),
      );
    } catch (e) {
      debugPrint('Não foi possível registrar o aparelho para push: $e');
    }
  }

  Future<void> _enviarToken(String token) async {
    try {
      await _notifications.registerToken(token, _plataforma);
      _tokenDoAparelho = token;
    } catch (e) {
      debugPrint('Falha ao registrar o token de push: $e');
    }
  }

  String get _plataforma =>
      defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android';

  /// Antes de limpar a sessão (o DELETE ainda leva o Bearer): o servidor
  /// para de mandar push desta conta para este aparelho.
  Future<void> _esquecerAparelho() async {
    await _refresh?.cancel();
    _refresh = null;
    final token = _tokenDoAparelho;
    _tokenDoAparelho = null;
    if (token == null) return;
    try {
      await _notifications.removeToken(token);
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

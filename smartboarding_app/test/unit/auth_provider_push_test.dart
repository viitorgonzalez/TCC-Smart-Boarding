import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/core/providers/auth_provider.dart';
import 'package:smartboarding_app/core/push/push_service.dart';
import 'package:smartboarding_app/features/auth/services/google_auth_service.dart';

import '../support/fake_http.dart';

class _Push extends NoopPushService {
  _Push();

  final refresh = StreamController<String>.broadcast();
  int permissoes = 0;
  String? tokenAtual = 't1';

  @override
  Future<void> requestPermission() async => permissoes++;

  @override
  Future<String?> token() async => tokenAtual;

  @override
  Stream<String> get onTokenRefresh => refresh.stream;
}

class _Google extends Fake implements GoogleAuthService {
  @override
  Future<String?> signIn() async => 'id-token';

  @override
  Future<void> signOut() async {}
}

const _sessao = {
  'data': {
    'token': 'jwt-novo',
    'fullName': 'Fernanda Lima',
    'role': 'STUDENT',
    'email': 'fernanda@edu.unifor.br',
  },
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Push push;
  setUp(() => push = _Push());
  tearDown(() => push.refresh.close());

  List<Map<String, dynamic>> registros(FakeHttpAdapter http) => http.requests
      .where((r) => r.method == 'POST' && r.path == '/api/devices/token')
      .map((r) => Map<String, dynamic>.from(r.data as Map))
      .toList();

  Future<FakeHttpAdapter> api({String? sessaoSalva}) async {
    final http = await installFakeHttp(token: sessaoSalva);
    http.on('POST', '/api/auth/login', body: _sessao);
    http.on('POST', '/api/auth/google', body: _sessao);
    http.on('POST', '/api/auth/signup', body: _sessao);
    http.on('POST', '/api/devices/token');
    http.on('DELETE', '/api/devices/token');
    return http;
  }

  test('loginRegistraToken', () async {
    final http = await api();
    final auth = AuthProvider(push: push);

    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    expect(registros(http), [
      {'token': 't1', 'platform': 'android'},
    ]);
    expect(push.permissoes, 1);
  });

  test('loginComGoogleRegistraToken', () async {
    final http = await api();
    final auth = AuthProvider(push: push, googleAuth: _Google());

    await auth.signInWithGoogle();
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  });

  test('cadastro também registra o aparelho', () async {
    final http = await api();
    final auth = AuthProvider(push: push);

    await auth.signup(
      fullName: 'Fernanda Lima',
      email: 'fernanda@edu.unifor.br',
      password: 'segredo123',
    );
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  });

  // Quem abre o app já logado não passa pelo login de novo.
  test('sessaoSalvaRegistraTokenAoAbrir', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');

    await AuthProvider(push: push).init();
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
    expect(http.requests.last.headers['Authorization'], 'Bearer jwt-salvo');
  });

  test('sem sessão salva, abrir o app não registra nada', () async {
    final http = await api();

    await AuthProvider(push: push).init();
    await pumpEventQueue();

    expect(registros(http), isEmpty);
  });

  test('refreshDoTokenRegistraONovo', () async {
    final http = await api();
    final auth = AuthProvider(push: push);
    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    push.refresh.add('t2');
    await pumpEventQueue();

    expect(registros(http).last, {'token': 't2', 'platform': 'android'});
  });

  // Logout: o servidor esquece este aparelho enquanto a sessão ainda vale
  // (o DELETE precisa do Bearer), e só depois a sessão é limpa.
  test('logoutRemoveTokenAntesDeLimparSessao', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();

    await auth.logout();

    final delete = http.requests.singleWhere((r) => r.method == 'DELETE');
    expect(delete.path, '/api/devices/token');
    expect(delete.data, {'token': 't1'});
    expect(delete.headers['Authorization'], 'Bearer jwt-salvo');
    expect(auth.status, AuthStatus.unauthenticated);
  });

  test('depois do logout, token novo não é registrado', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();
    await auth.logout();

    push.refresh.add('t2');
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  });

  test('falhaAoRegistrarNaoAtrapalhaLogin', () async {
    final http = await api();
    http.on('POST', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push);

    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    expect(auth.status, AuthStatus.authenticated);
  });

  test('falha ao remover o token não impede o logout', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    http.on('DELETE', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();

    await auth.logout();

    expect(auth.status, AuthStatus.unauthenticated);
  });

  test('semPushNaoChamaApi', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    final auth = AuthProvider(googleAuth: _Google());
    await auth.init();
    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await auth.logout();
    await pumpEventQueue();

    expect(
      http.requests.where((r) => r.path.startsWith('/api/devices')),
      isEmpty,
    );
  });

  test('sem token no início, o token que chega depois é registrado', () async {
    final http = await api();
    push.tokenAtual = null;
    final auth = AuthProvider(push: push);
    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();
    expect(registros(http), isEmpty);

    push.refresh.add('t2');
    await pumpEventQueue();

    expect(registros(http), [
      {'token': 't2', 'platform': 'android'},
    ]);
  });

  // O registro desta sessão falhou, mas uma sessão anterior pode ter deixado o
  // token deste aparelho no servidor: o logout tenta removê-lo mesmo assim.
  test('logout remove o token mesmo se o registro tiver falhado', () async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    http.on('POST', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();

    await auth.logout();

    final delete = http.requests.singleWhere((r) => r.method == 'DELETE');
    expect(delete.data, {'token': 't1'});
  });

  // Dois tokens novos seguidos: o segundo só vai depois do primeiro responder,
  // e o logout remove o último emitido.
  test(
    'tokens novos são registrados em ordem e o logout remove o último',
    () async {
      final http = await api();
      final auth = AuthProvider(push: push, googleAuth: _Google());
      await auth.login('fernanda@edu.unifor.br', 'sb@2026');
      await pumpEventQueue();
      final lento = Completer<void>();
      http.segurar = (r) async {
        if (r.method == 'POST' && (r.data as Map)['token'] == 't2') {
          await lento.future;
        }
      };

      push.refresh.add('t2');
      push.refresh.add('t3');
      await pumpEventQueue();
      expect(registros(http).last['token'], 't2', reason: 't3 espera o t2');

      lento.complete();
      await pumpEventQueue();
      expect(registros(http).map((r) => r['token']), ['t1', 't2', 't3']);

      await auth.logout();
      final delete = http.requests.singleWhere((r) => r.method == 'DELETE');
      expect(delete.data, {'token': 't3'});
    },
  );

  // Logout logo depois do login, com o registro ainda sem resposta: o logout
  // espera o registro terminar e remove o token antes de limpar a sessão.
  test(
    'logout com registro pendente remove o token e não volta a ouvir',
    () async {
      final http = await api();
      final lento = Completer<void>();
      http.segurar = (r) async {
        if (r.method == 'POST' && r.path == '/api/devices/token') {
          await lento.future;
        }
      };
      final auth = AuthProvider(push: push, googleAuth: _Google());
      await auth.login('fernanda@edu.unifor.br', 'sb@2026');
      await pumpEventQueue();

      final saindo = auth.logout();
      await pumpEventQueue();
      lento.complete();
      await saindo;

      final delete = http.requests.singleWhere((r) => r.method == 'DELETE');
      expect(delete.data, {'token': 't1'});
      expect(delete.headers['Authorization'], 'Bearer jwt-novo');

      push.refresh.add('t2');
      await pumpEventQueue();
      expect(registros(http), hasLength(1));
    },
  );
}

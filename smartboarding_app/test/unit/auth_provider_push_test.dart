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
  dynamic antesDeCadaCaso() => push = _Push();
  setUp(antesDeCadaCaso);
  dynamic depoisDeCadaCaso() => push.refresh.close();
  tearDown(depoisDeCadaCaso);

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

  // Caso 'loginRegistraToken' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> loginRegistraToken() async {
    final http = await api();
    final auth = AuthProvider(push: push);

    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    expect(registros(http), [
      {'token': 't1', 'platform': 'android'},
    ]);
    expect(push.permissoes, 1);
  }

  // Caso 'loginComGoogleRegistraToken' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> loginComGoogleRegistraToken() async {
    final http = await api();
    final auth = AuthProvider(push: push, googleAuth: _Google());

    await auth.signInWithGoogle();
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  }

  // Caso 'cadastro também registra o aparelho' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> cadastroTambemRegistraOAparelho() async {
    final http = await api();
    final auth = AuthProvider(push: push);

    await auth.signup(
      fullName: 'Fernanda Lima',
      email: 'fernanda@edu.unifor.br',
      password: 'segredo123',
    );
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  }

  // Quem abre o app já logado não passa pelo login de novo.
  // Caso 'sessaoSalvaRegistraTokenAoAbrir' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> sessaoSalvaRegistraTokenAoAbrir() async {
    final http = await api(sessaoSalva: 'jwt-salvo');

    await AuthProvider(push: push).init();
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
    expect(http.requests.last.headers['Authorization'], 'Bearer jwt-salvo');
  }

  // Caso 'sem sessão salva, abrir o app não registra nada' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> semSessaoSalvaAbrirOAppNaoRegistraNada() async {
    final http = await api();

    await AuthProvider(push: push).init();
    await pumpEventQueue();

    expect(registros(http), isEmpty);
  }

  // Caso 'refreshDoTokenRegistraONovo' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> refreshDoTokenRegistraONovo() async {
    final http = await api();
    final auth = AuthProvider(push: push);
    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    push.refresh.add('t2');
    await pumpEventQueue();

    expect(registros(http).last, {'token': 't2', 'platform': 'android'});
  }

  // Logout: o servidor esquece este aparelho enquanto a sessão ainda vale
  // (o DELETE precisa do Bearer), e só depois a sessão é limpa.
  // Caso 'logoutRemoveTokenAntesDeLimparSessao' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> logoutRemoveTokenAntesDeLimparSessao() async {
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
  }

  // Caso 'depois do logout, token novo não é registrado' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> depoisDoLogoutTokenNovoNaoERegistrado() async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();
    await auth.logout();

    push.refresh.add('t2');
    await pumpEventQueue();

    expect(registros(http), hasLength(1));
  }

  // Caso 'falhaAoRegistrarNaoAtrapalhaLogin' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> falhaAoRegistrarNaoAtrapalhaLogin() async {
    final http = await api();
    http.on('POST', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push);

    await auth.login('fernanda@edu.unifor.br', 'sb@2026');
    await pumpEventQueue();

    expect(auth.status, AuthStatus.authenticated);
  }

  // Caso 'falha ao remover o token não impede o logout' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> falhaAoRemoverOTokenNaoImpedeOLogout() async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    http.on('DELETE', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();

    await auth.logout();

    expect(auth.status, AuthStatus.unauthenticated);
  }

  // Caso 'semPushNaoChamaApi' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> semPushNaoChamaApi() async {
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
  }

  // Caso 'sem token no início, o token que chega depois é registrado' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> semTokenNoInicioOTokenQueChegaDepoisERegistrado() async {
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
  }

  // O registro desta sessão falhou, mas uma sessão anterior pode ter deixado o
  // token deste aparelho no servidor: o logout tenta removê-lo mesmo assim.
  // Caso 'logout remove o token mesmo se o registro tiver falhado' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> logoutRemoveOTokenMesmoSeORegistroTiverFalhado() async {
    final http = await api(sessaoSalva: 'jwt-salvo');
    http.on('POST', '/api/devices/token', status: 500);
    final auth = AuthProvider(push: push, googleAuth: _Google());
    await auth.init();
    await pumpEventQueue();

    await auth.logout();

    final delete = http.requests.singleWhere((r) => r.method == 'DELETE');
    expect(delete.data, {'token': 't1'});
  }

  // Dois tokens novos seguidos: o segundo só vai depois do primeiro responder,
  // e o logout remove o último emitido.
  // Caso 'tokens novos são registrados em ordem e o logout remove o último' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> tokensNovosSaoRegistradosEmOrdemEOLogoutRemoveOUltimo() async {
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
  }

  // Logout logo depois do login, com o registro ainda sem resposta: o logout
  // espera o registro terminar e remove o token antes de limpar a sessão.
  // Caso 'logout com registro pendente remove o token e não volta a ouvir' do teste 'o aparelho acompanha a sessão no push'.
  Future<void> logoutComRegistroPendenteRemoveOTokenENaoVoltaAOuvir() async {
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
  }

  test('o aparelho acompanha a sessão no push', () async {
    await loginRegistraToken();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await loginComGoogleRegistraToken();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await cadastroTambemRegistraOAparelho();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await sessaoSalvaRegistraTokenAoAbrir();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await semSessaoSalvaAbrirOAppNaoRegistraNada();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await refreshDoTokenRegistraONovo();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await logoutRemoveTokenAntesDeLimparSessao();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await depoisDoLogoutTokenNovoNaoERegistrado();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await falhaAoRegistrarNaoAtrapalhaLogin();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await falhaAoRemoverOTokenNaoImpedeOLogout();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await semPushNaoChamaApi();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await semTokenNoInicioOTokenQueChegaDepoisERegistrado();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await logoutRemoveOTokenMesmoSeORegistroTiverFalhado();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await tokensNovosSaoRegistradosEmOrdemEOLogoutRemoveOUltimo();
    await depoisDeCadaCaso();
    await antesDeCadaCaso();
    await logoutComRegistroPendenteRemoveOTokenENaoVoltaAOuvir();
  });
}

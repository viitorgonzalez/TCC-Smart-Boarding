import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:smartboarding_app/main.dart' as app;

const _studentEmail = 'fernanda@student.com';
const _studentPassword = 'sb@2026';
const _apiBaseUrl = String.fromEnvironment('API_BASE_URL');

/// Deixa o aluno no ponto de partida, pela API, antes de abrir o app:
/// - as contas do seed não têm endereço, e sem endereço o aluno não entra na
///   lista (RN29); o próprio aluno grava o endereço sem aprovação (RN34,
///   `PUT /api/me/address`);
/// - se uma rodada anterior o deixou inscrito, sai da lista, para o teste
///   poder rodar de novo no mesmo banco.
/// A entrada na lista continua sendo feita pela interface.
Future<void> _prepararAluno() async {
  final dio = Dio(BaseOptions(baseUrl: _apiBaseUrl));
  final login = await dio.post(
    '/api/auth/login',
    data: {'email': _studentEmail, 'password': _studentPassword},
  );
  final token = login.data['data']['token'] as String;
  await dio.put(
    '/api/me/address',
    data: {
      'zipCode': '35570-000',
      'street': 'Rua Dr. Teixeira Soares',
      'neighborhood': 'Centro',
      'city': 'Formiga',
      'state': 'MG',
      'streetNumber': '100',
    },
    options: Options(headers: {'Authorization': 'Bearer $token'}),
  );
  final hoje = await dio.get(
    '/api/lists/today',
    options: Options(headers: {'Authorization': 'Bearer $token'}),
  );
  for (final lista in hoje.data['data'] as List) {
    if (lista['enrolled'] == true) {
      await dio.delete(
        '/api/lists/${lista['id']}/entries',
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    }
  }
}

/// Bombeia em passos curtos até [finder] aparecer. No aparelho o tempo é
/// real: um `pumpAndSettle` com passo longo deixaria o banner de erro (que
/// some em 4 s) sumir antes da asserção, e a resposta da API não é um quadro.
Future<void> _pumpUntil(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 15),
}) async {
  final fim = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(fim)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (finder.evaluate().isNotEmpty) return;
  }
}

Future<void> _login(WidgetTester tester, String password) async {
  app.main();
  await tester.pumpAndSettle();

  await tester.enterText(
    find.byKey(const Key('login_email_field')),
    _studentEmail,
  );
  await tester.enterText(
    find.byKey(const Key('login_password_field')),
    password,
  );
  // Fecha o teclado antes de tocar: com ele aberto o botão pode ficar coberto.
  FocusManager.instance.primaryFocus?.unfocus();
  await tester.pumpAndSettle();

  final submit = find.byKey(const Key('login_submit_button'));
  await tester.ensureVisible(submit);
  await tester.pumpAndSettle();
  await tester.tap(submit);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  group('Autenticação e entrada na lista do aluno', () {
    testWidgets('credencial inválida mostra erro e não sai do login', (
      tester,
    ) async {
      await _login(tester, 'senha-errada-de-proposito');
      // A mensagem da API tem prioridade sobre o texto genérico do app.
      final erro = find.text('Credenciais inválidas');
      await _pumpUntil(tester, erro);

      expect(erro, findsOneWidget);
      expect(find.byKey(const Key('login_email_field')), findsOneWidget);
    });

    testWidgets('conta do seed entra no app e entra na lista de hoje', (
      tester,
    ) async {
      await _prepararAluno();
      await _login(tester, _studentPassword);
      await _pumpUntil(tester, find.byKey(const Key('student_open_profile')));

      // Saiu do login e caiu na home do aluno.
      expect(find.byKey(const Key('login_email_field')), findsNothing);
      expect(find.byKey(const Key('student_open_profile')), findsOneWidget);

      // O card de status da home abre a "Lista de hoje".
      final status = find.text('Você ainda não entrou');
      await _pumpUntil(tester, status);
      expect(
        status,
        findsOneWidget,
        reason: 'esperava uma lista aberta hoje para a rota do aluno',
      );
      await tester.tap(status);
      await tester.pumpAndSettle();

      // FilledButton.icon é uma subclasse: procurar pelo texto, não pelo tipo.
      final entrarNaLista = find.text('Entrar na lista');
      await _pumpUntil(tester, entrarNaLista);
      expect(entrarNaLista, findsWidgets);
      await tester.tap(entrarNaLista.first);
      await tester.pumpAndSettle();

      expect(find.text('Escolha a direção'), findsOneWidget);
      await tester.tap(find.byType(ListTile).first);
      final naLista = find.text('Você está na lista');
      await _pumpUntil(tester, naLista);

      expect(naLista, findsOneWidget);

      // A "Lista de hoje" tem um mapa que busca blocos no OpenStreetMap. Se o
      // teste acabar com uma conexão pendente, o descarte da tela a cancela e
      // o dart:io lança um SocketException atrasado, que o runner atribui a
      // outro teste. Dá tempo de os blocos terminarem de carregar.
      await Future<void>.delayed(const Duration(seconds: 5));
      await tester.pump();
    });
  });
}

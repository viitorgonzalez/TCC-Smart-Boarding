import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartboarding_app/core/widgets/app_card.dart';
import 'package:smartboarding_app/features/home/my_route_screen.dart';
import 'package:smartboarding_app/features/lists/providers/student_list_provider.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';
import 'package:smartboarding_app/features/profile/providers/me_provider.dart';

import '../support/fake_http.dart';

/// RF07: a "Lista de hoje" do aluno (seção 5.1.3) atualiza a contagem
/// sozinha, sem reabrir a tela.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  void hojeCom(int total) => http.on(
    'GET',
    '/api/lists/today',
    body: {
      'data': [
        {
          'id': 'l1',
          'routeId': 'rota-1',
          'routeName': 'Rota Universitária',
          'date': '2026-10-14',
          'status': 'OPEN',
          'totalEntries': total,
          'enrolled': false,
          'closeTime': '16:00:00',
        },
      ],
    },
  );

  int pedidosDaLista() =>
      http.requests.where((r) => r.path == '/api/lists/today').length;

  Future<void> abrir(WidgetTester tester) async {
    http = await installFakeHttp(token: 'jwt');
    http.always(body: {'data': {}});
    hojeCom(7);
    final lists = StudentListProvider(ListService());
    // O setUserEmail já dispara a carga; espera ela terminar de verdade.
    await tester.runAsync(() async {
      lists.setUserEmail('fernanda@edu.unifor.br');
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: lists),
          ChangeNotifierProvider(create: (_) => MeProvider()),
        ],
        child: const MaterialApp(home: MyRouteScreen()),
      ),
    );
    await tester.pump();
  }

  Finder confirmados(String valor) => find.widgetWithText(StatBlock, valor);

  // Caso 'a contagem muda sem reabrir a tela' do teste 'minha rota se atualiza sozinha'.
  Future<void> aContagemMudaSemReabrirATela(WidgetTester tester) async {
    await abrir(tester);
    expect(confirmados('7'), findsOneWidget);

    hojeCom(8);
    await tester.pump(MyRouteScreen.pollInterval + const Duration(seconds: 1));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    await tester.pump();

    expect(confirmados('8'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  }

  // Caso 'sair da tela para o polling' do teste 'minha rota se atualiza sozinha'.
  Future<void> sairDaTelaParaOPolling(WidgetTester tester) async {
    await abrir(tester);
    final antes = pedidosDaLista();

    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(seconds: 45));

    expect(pedidosDaLista(), antes);
  }

  testWidgets('minha rota se atualiza sozinha', (tester) async {
    await aContagemMudaSemReabrirATela(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await sairDaTelaParaOPolling(tester);
  });
}

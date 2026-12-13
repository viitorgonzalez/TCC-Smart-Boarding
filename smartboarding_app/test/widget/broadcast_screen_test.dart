import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartboarding_app/features/notifications/providers/notification_provider.dart';
import 'package:smartboarding_app/features/notifications/screens/broadcast_screen.dart';
import 'package:smartboarding_app/features/notifications/services/notification_service.dart';
import 'package:smartboarding_app/features/routes/providers/route_provider.dart';
import 'package:smartboarding_app/features/routes/services/route_service.dart';

import '../support/fake_http.dart';

Map<String, dynamic> _rota(String id, String nome) => {
  'id': id,
  'name': nome,
  'isActive': true,
  'createdAt': '2026-08-14T18:25:58',
};

const _formiga = 'rota-formiga';
const _arcos = 'rota-arcos';

Future<FakeHttpAdapter> _tela(
  WidgetTester tester,
  List<Map<String, dynamic>> rotas,
) async {
  final http = await installFakeHttp(token: 'jwt-admin');
  http.on('GET', '/api/routes', body: {'data': rotas});
  http.on('POST', '/api/notifications/broadcast', body: {'data': {}});

  final routes = RouteProvider(RouteService());
  await tester.runAsync(routes.load);

  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: routes),
        ChangeNotifierProvider(
          create: (_) => NotificationProvider(NotificationService()),
        ),
      ],
      child: const MaterialApp(home: Scaffold(body: BroadcastScreen())),
    ),
  );
  // Com uma rota só, a tela a seleciona num post-frame callback.
  await tester.pump();
  await tester.pump();
  return http;
}

Future<Map<String, dynamic>> _enviar(
  WidgetTester tester,
  FakeHttpAdapter http,
) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'Feriado');
  await tester.enterText(find.byType(TextFormField).at(1), 'Sem transporte');
  await tester.ensureVisible(find.text('Enviar aviso'));
  await tester.tap(find.text('Enviar aviso'));
  await tester.pumpAndSettle();
  final post = http.requests.singleWhere((r) => r.method == 'POST');
  return Map<String, dynamic>.from(post.data as Map);
}

void main() {
  // Figura 5.9(b): admin com uma rota só. A tela não ganha a opção geral e o
  // aviso vai para a rota, como no print.
  // Caso 'comUmaRotaATelaFicaComoNaFigura59b' do teste 'envio de aviso para uma rota ou para todas (RF14)'.
  Future<void> comUmaRotaATelaFicaComoNaFigura59b(WidgetTester tester) async {
    final http = await _tela(tester, [
      _rota(_formiga, 'Rota Universitária de Formiga'),
    ]);

    expect(find.text('Todas as rotas'), findsNothing);
    expect(find.text('O aviso vai para quem pega essa rota.'), findsOneWidget);
    expect(find.byType(RadioListTile<String?>), findsOneWidget);

    final corpo = await _enviar(tester, http);
    expect(corpo['routeId'], _formiga);
  }

  // RF14 / Tabela 4.12 (UC09, passo 3): "escolher se o envio é geral ou para
  // uma rota". Com mais de uma rota, a opção geral aparece.
  // Caso 'comVariasRotasDaParaEnviarParaTodas' do teste 'envio de aviso para uma rota ou para todas (RF14)'.
  Future<void> comVariasRotasDaParaEnviarParaTodas(WidgetTester tester) async {
    final http = await _tela(tester, [
      _rota(_formiga, 'Rota Universitária de Formiga'),
      _rota(_arcos, 'Rota de Arcos'),
    ]);

    expect(find.text('Todas as rotas'), findsOneWidget);
    await tester.tap(find.text('Todas as rotas'));
    await tester.pump();

    final corpo = await _enviar(tester, http);
    expect(corpo.containsKey('routeId'), isFalse);
    expect(corpo['title'], 'Feriado');
  }

  // Caso 'comVariasRotasAindaDaParaEscolherUma' do teste 'envio de aviso para uma rota ou para todas (RF14)'.
  Future<void> comVariasRotasAindaDaParaEscolherUma(WidgetTester tester) async {
    final http = await _tela(tester, [
      _rota(_formiga, 'Rota Universitária de Formiga'),
      _rota(_arcos, 'Rota de Arcos'),
    ]);

    await tester.tap(find.text('Rota de Arcos'));
    await tester.pump();

    final corpo = await _enviar(tester, http);
    expect(corpo['routeId'], _arcos);
  }

  testWidgets('envio de aviso para uma rota ou para todas (RF14)', (
    tester,
  ) async {
    await comUmaRotaATelaFicaComoNaFigura59b(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await comVariasRotasDaParaEnviarParaTodas(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await comVariasRotasAindaDaParaEscolherUma(tester);
  });
}

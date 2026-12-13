import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smartboarding_app/core/widgets/loading_card.dart';
import 'package:smartboarding_app/features/lists/models/daily_list_model.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';
import 'package:smartboarding_app/features/lists/widgets/daily_list_section.dart';

import '../support/fake_http.dart';

class _ListServiceMock extends Mock implements ListService {}

/// Seção "Lista de hoje" do detalhe da rota (admin, seção 5.1.7).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  Map<String, dynamic> listaDeHoje({int total = 7, String status = 'OPEN'}) => {
    'id': 'l1',
    'routeId': 'rota-1',
    'routeName': 'Rota Universitária',
    'date': '2026-10-14',
    'status': status,
    'totalEntries': total,
    'closeTime': '16:00:00',
    'entriesByInstitution': [
      {'name': 'UNIFOR-MG', 'count': total},
    ],
  };

  void hojeCom({int total = 7, String status = 'OPEN'}) => http.on(
    'GET',
    '/api/lists',
    body: {
      'data': [listaDeHoje(total: total, status: status)],
    },
  );

  Future<void> abrir(WidgetTester tester, {ListService? service}) async {
    http = await installFakeHttp(token: 'jwt');
    http.always(body: {'data': {}});
    hojeCom();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DailyListSection(
              service: service,
              routeId: 'rota-1',
              openTime: '05:00:00',
              closeTime: '16:00:00',
              onScheduleChanged: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  // Caso 'a seção mostra contagem, situação e botões' do teste 'a seção da lista do dia se atualiza sozinha'.
  Future<void> aSecaoMostraContagemSituacaoEBotoes(WidgetTester tester) async {
    await abrir(tester);

    expect(find.text('7 inscritos'), findsOneWidget);
    expect(find.text('Aberta'), findsOneWidget);
    expect(find.text('UNIFOR-MG'), findsOneWidget);
    expect(find.text('Conduzir trajeto'), findsOneWidget);
    expect(find.text('Ver inscritos'), findsOneWidget);
    expect(find.text('Fechar agora'), findsOneWidget);
    expect(find.byTooltip('Apagar lista'), findsOneWidget);
  }

  int pedidosDaLista() =>
      http.requests.where((r) => r.path == '/api/lists').length;

  // Caso 'a contagem muda sem reabrir a tela' do teste 'a seção da lista do dia se atualiza sozinha'.
  Future<void> aContagemMudaSemReabrirATela(WidgetTester tester) async {
    await abrir(tester);

    hojeCom(total: 8);
    await tester.pump(
      DailyListSection.pollInterval + const Duration(seconds: 1),
    );
    expect(find.byType(LoadingCard), findsNothing);
    await tester.pump();

    expect(find.text('8 inscritos'), findsOneWidget);
    expect(find.byType(LoadingCard), findsNothing);
  }

  // Caso 'falha no tique não mostra erro e mantém o card' do teste 'a seção da lista do dia se atualiza sozinha'.
  Future<void> falhaNoTiqueNaoMostraErroEMantemOCard(
    WidgetTester tester,
  ) async {
    await abrir(tester);

    http.on('GET', '/api/lists', status: 500, body: {'error': 'Falhou'});
    await tester.pump(
      DailyListSection.pollInterval + const Duration(seconds: 1),
    );
    // O erro do Dio passa por interceptors; dá tempo de o snackbar entrar.
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('7 inscritos'), findsOneWidget);
    // showErrorSnackBar é um banner no topo com o texto do erro.
    expect(find.textContaining('Falhou'), findsNothing);
  }

  // Caso 'sair da tela para o polling' do teste 'a seção da lista do dia se atualiza sozinha'.
  Future<void> sairDaTelaParaOPolling(WidgetTester tester) async {
    await abrir(tester);
    final antes = pedidosDaLista();

    await tester.pumpWidget(const MaterialApp(home: Scaffold()));
    await tester.pump(const Duration(seconds: 45));

    expect(pedidosDaLista(), antes);
  }

  // Caso 'tique atrasado não desfaz o fechamento' do teste 'a seção da lista do dia se atualiza sozinha'.
  Future<void> tiqueAtrasadoNaoDesfazOFechamento(WidgetTester tester) async {
    final service = _ListServiceMock();
    DailyList hoje(String status) =>
        DailyList.fromJson(listaDeHoje(status: status));
    final tiqueLento = Completer<List<DailyList>>();
    var chamada = 0;
    when(() => service.getListsByDate(any())).thenAnswer((_) {
      chamada++;
      if (chamada == 1) return Future.value([hoje('OPEN')]);
      if (chamada == 2) return tiqueLento.future;
      return Future.value([hoje('CLOSED')]);
    });
    when(
      () => service.setListStatus('l1', 'CLOSED', any()),
    ).thenAnswer((_) async {});
    await abrir(tester, service: service);

    // Tique sai e fica pendurado.
    await tester.pump(DailyListSection.pollInterval);
    // Admin fecha a lista enquanto isso.
    await tester.tap(find.text('Fechar agora'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Ônibus quebrou hoje');
    await tester.tap(find.text('Fechar e avisar'));
    await tester.pumpAndSettle();
    expect(find.text('Fechada'), findsOneWidget);

    tiqueLento.complete([hoje('OPEN')]);
    // A resposta entra num microtask e só aparece no quadro seguinte.
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Fechada'), findsOneWidget);
    expect(find.text('Aberta'), findsNothing);
  }

  testWidgets('a seção da lista do dia se atualiza sozinha', (tester) async {
    await aSecaoMostraContagemSituacaoEBotoes(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await aContagemMudaSemReabrirATela(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await falhaNoTiqueNaoMostraErroEMantemOCard(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await sairDaTelaParaOPolling(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await tiqueAtrasadoNaoDesfazOFechamento(tester);
  });
}

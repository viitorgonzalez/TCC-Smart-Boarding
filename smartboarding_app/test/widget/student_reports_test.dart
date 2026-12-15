import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/core/widgets/app_list_group.dart';
import 'package:smartboarding_app/features/reports/screens/student_report_detail_screen.dart';
import 'package:smartboarding_app/features/reports/screens/student_reports_screen.dart';

import '../support/fake_http.dart';
import '../support/student_report_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  Future<void> antesDeCadaCaso() async {
    http = await installFakeHttp(token: 'jwt');
    http.on('GET', '/api/me/reports/r1', body: {'data': detalheDoAluno});
  }

  setUp(antesDeCadaCaso);

  Future<void> abrir(WidgetTester tester, Widget tela) async {
    await tester.pumpWidget(MaterialApp(home: tela));
    await tester.pumpAndSettle();
  }

  // Caso 'lista mostra data, rota e total' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> listaMostraDataRotaETotal(WidgetTester tester) async {
    http.on(
      'GET',
      '/api/me/reports',
      body: {
        'data': [resumoDoAluno],
      },
    );

    await abrir(tester, const StudentReportsScreen());

    expect(find.text('Rota Universitária'), findsOneWidget);
    expect(find.textContaining('14/10/2026'), findsOneWidget);
    expect(find.textContaining('4 inscritos'), findsOneWidget);
    // Mesmo cartão da lista do admin (Figura 5.10a), não uma linha solta.
    expect(find.byType(AppListGroup), findsOneWidget);
    expect(find.byType(AppListItem), findsOneWidget);
  }

  // Caso 'lista vazia explica a janela de 7 dias' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> listaVaziaExplicaAJanelaDe7Dias(WidgetTester tester) async {
    http.on('GET', '/api/me/reports', body: {'data': []});

    await abrir(tester, const StudentReportsScreen());

    expect(find.text('Nenhum relatório nos últimos 7 dias'), findsOneWidget);
  }

  // Caso 'tocar num relatório abre o detalhe' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> tocarNumRelatorioAbreODetalhe(WidgetTester tester) async {
    http.on(
      'GET',
      '/api/me/reports',
      body: {
        'data': [resumoDoAluno],
      },
    );
    await abrir(tester, const StudentReportsScreen());

    await tester.tap(find.text('Rota Universitária'));
    await tester.pumpAndSettle();

    expect(find.byType(StudentReportDetailScreen), findsOneWidget);
  }

  // Caso 'detalhe mostra direções, passageiros e veículos' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> detalheMostraDirecoesPassageirosEVeiculos(
    WidgetTester tester,
  ) async {
    await abrir(tester, const StudentReportDetailScreen(reportId: 'r1'));

    // Cabeçalho como o da Figura 5.10b: nome da rota na barra e no cartão.
    expect(find.text('Rota Universitária'), findsNWidgets(2));
    // Veículo proposto no cartão, logo abaixo de "Total de volta", no mesmo
    // formato do "Transporte previsto" da lista de hoje.
    expect(find.text('Veículo proposto: '), findsOneWidget);
    expect(find.text('Van 01 · 15 lugares'), findsOneWidget);
    expect(find.textContaining('sem lugar'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Van 01 · 15 lugares')).dy,
      greaterThan(tester.getTopLeft(find.text('Total de volta: ')).dy),
    );
    expect(find.text('Ida e volta: 2'), findsOneWidget);
    expect(find.text('Só ida: 1'), findsOneWidget);
    expect(find.text('Só volta: 1'), findsOneWidget);
    expect(find.text('Lista de inscritos'), findsOneWidget);
    expect(find.text('Passageiros'), findsNothing);
    await tester.scrollUntilVisible(find.text('Davi Melo'), 200);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.byTooltip('Incluído pelo admin'), findsOneWidget);
    expect(find.text('Veículos propostos'), findsNothing);
  }

  // Caso 'detalhe não mostra e-mail' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> detalheNaoMostraEMail(WidgetTester tester) async {
    await abrir(tester, const StudentReportDetailScreen(reportId: 'r1'));

    expect(find.textContaining('@'), findsNothing);
  }

  // Caso 'relatório fora do alcance mostra erro sem quebrar' do teste 'relatórios do aluno: lista e detalhe'.
  Future<void> relatorioForaDoAlcanceMostraErroSemQuebrar(
    WidgetTester tester,
  ) async {
    http.on(
      'GET',
      '/api/me/reports/r2',
      status: 404,
      body: {'code': 'NOT_FOUND', 'error': 'Relatório não encontrado.'},
    );

    await abrir(tester, const StudentReportDetailScreen(reportId: 'r2'));

    expect(find.text('Relatório não encontrado.'), findsOneWidget);
  }

  testWidgets('relatórios do aluno: lista e detalhe', (tester) async {
    await listaMostraDataRotaETotal(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await antesDeCadaCaso();
    await listaVaziaExplicaAJanelaDe7Dias(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await antesDeCadaCaso();
    await tocarNumRelatorioAbreODetalhe(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await antesDeCadaCaso();
    await detalheMostraDirecoesPassageirosEVeiculos(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await antesDeCadaCaso();
    await detalheNaoMostraEMail(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await antesDeCadaCaso();
    await relatorioForaDoAlcanceMostraErroSemQuebrar(tester);
  });
}

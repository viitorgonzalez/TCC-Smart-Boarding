import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/reports/screens/student_report_detail_screen.dart';
import 'package:smartboarding_app/features/reports/screens/student_reports_screen.dart';

import '../support/fake_http.dart';
import '../support/student_report_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  setUp(() async {
    http = await installFakeHttp(token: 'jwt');
    http.on('GET', '/api/me/reports/r1', body: {'data': detalheDoAluno});
  });

  Future<void> abrir(WidgetTester tester, Widget tela) async {
    await tester.pumpWidget(MaterialApp(home: tela));
    await tester.pumpAndSettle();
  }

  testWidgets('lista mostra data, rota e total', (tester) async {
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
  });

  testWidgets('lista vazia explica a janela de 7 dias', (tester) async {
    http.on('GET', '/api/me/reports', body: {'data': []});

    await abrir(tester, const StudentReportsScreen());

    expect(find.text('Nenhum relatório nos últimos 7 dias'), findsOneWidget);
  });

  testWidgets('tocar num relatório abre o detalhe', (tester) async {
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
  });

  testWidgets('detalhe mostra direções, passageiros e veículos', (
    tester,
  ) async {
    await abrir(tester, const StudentReportDetailScreen(reportId: 'r1'));

    expect(find.text('Ida e volta: 2'), findsOneWidget);
    expect(find.text('Só ida: 1'), findsOneWidget);
    expect(find.text('Só volta: 1'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Davi Melo'), 200);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.byTooltip('Incluído pelo admin'), findsOneWidget);
    await tester.scrollUntilVisible(find.textContaining('Van 01'), 200);
    expect(find.textContaining('15 lugares'), findsOneWidget);
  });

  testWidgets('detalhe não mostra e-mail', (tester) async {
    await abrir(tester, const StudentReportDetailScreen(reportId: 'r1'));

    expect(find.textContaining('@'), findsNothing);
  });

  testWidgets('relatório fora do alcance mostra erro sem quebrar', (
    tester,
  ) async {
    http.on(
      'GET',
      '/api/me/reports/r2',
      status: 404,
      body: {'code': 'NOT_FOUND', 'error': 'Relatório não encontrado.'},
    );

    await abrir(tester, const StudentReportDetailScreen(reportId: 'r2'));

    expect(find.text('Relatório não encontrado.'), findsOneWidget);
  });
}

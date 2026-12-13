import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/reports/services/report_service.dart';

import '../support/fake_http.dart';
import '../support/student_report_fixtures.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  Future<void> antesDeCadaCaso() async {
    http = await installFakeHttp(token: 'jwt');
  }

  setUp(antesDeCadaCaso);

  // Caso 'lista usa o endpoint do aluno' do teste 'relatórios do aluno usam o endpoint do aluno'.
  Future<void> listaUsaOEndpointDoAluno() async {
    http.on(
      'GET',
      '/api/me/reports',
      body: {
        'data': [resumoDoAluno],
      },
    );

    final reports = await ReportService().getMyReports();

    expect(http.requests.single.path, '/api/me/reports');
    expect(reports.single.id, 'r1');
    expect(reports.single.routeName, 'Rota Universitária');
    expect(reports.single.listDate, '2026-10-14');
    expect(reports.single.totalEntries, 4);
  }

  // Caso 'detalhe traz direções, passageiros e veículos' do teste 'relatórios do aluno usam o endpoint do aluno'.
  Future<void> detalheTrazDirecoesPassageirosEVeiculos() async {
    http.on('GET', '/api/me/reports/r1', body: {'data': detalheDoAluno});

    final report = await ReportService().getMyReport('r1');

    expect(report.roundTrip, 2);
    expect(report.toCampus, 1);
    expect(report.fromCampus, 1);
    expect(report.passengers.first.fullName, 'Ana Souza');
    expect(report.passengers.first.addedByAdmin, isTrue);
    expect(report.passengers.first.tripType, 'ROUND_TRIP');
    expect(report.vehicles.single.label, 'Van 01');
    expect(report.vehicles.single.capacity, 15);
    expect(report.capacityShortfall, 0);
  }

  test('relatórios do aluno usam o endpoint do aluno', () async {
    await listaUsaOEndpointDoAluno();
    await antesDeCadaCaso();
    await detalheTrazDirecoesPassageirosEVeiculos();
  });
}

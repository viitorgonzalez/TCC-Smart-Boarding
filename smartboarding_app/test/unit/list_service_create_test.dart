import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';

import '../support/fake_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  Future<void> antesDeCadaCaso() async {
    http = await installFakeHttp();
    http.on('POST', '/api/lists', status: 201, body: {'data': {}});
  }

  setUp(antesDeCadaCaso);

  // Caso 'no horário, cria sem motivo' do teste 'criar lista manda o motivo só fora do horário'.
  Future<void> noHorarioCriaSemMotivo() async {
    await ListService().createList('r1', DateTime(2026, 10, 14));

    expect(http.requests.single.data, {'routeId': 'r1', 'date': '2026-10-14'});
  }

  // Caso 'fora do horário, manda o motivo junto' do teste 'criar lista manda o motivo só fora do horário'.
  Future<void> foraDoHorarioMandaOMotivoJunto() async {
    await ListService().createList(
      'r1',
      DateTime(2026, 10, 14),
      reason: 'Ônibus extra',
    );

    expect(http.requests.single.data, {
      'routeId': 'r1',
      'date': '2026-10-14',
      'reason': 'Ônibus extra',
    });
  }

  test('criar lista manda o motivo só fora do horário', () async {
    await noHorarioCriaSemMotivo();
    await antesDeCadaCaso();
    await foraDoHorarioMandaOMotivoJunto();
  });
}

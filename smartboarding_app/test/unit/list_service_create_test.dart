import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';

import '../support/fake_http.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHttpAdapter http;

  setUp(() async {
    http = await installFakeHttp();
    http.on('POST', '/api/lists', status: 201, body: {'data': {}});
  });

  test('no horário, cria sem motivo', () async {
    await ListService().createList('r1', DateTime(2026, 10, 14));

    expect(http.requests.single.data, {'routeId': 'r1', 'date': '2026-10-14'});
  });

  test('fora do horário, manda o motivo junto', () async {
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
  });
}

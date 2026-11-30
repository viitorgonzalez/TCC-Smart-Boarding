import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/lists/widgets/daily_list_section.dart';

import '../support/fake_http.dart';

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

  Future<void> abrir(WidgetTester tester) async {
    http = await installFakeHttp(token: 'jwt');
    http.always(body: {'data': {}});
    hojeCom();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: DailyListSection(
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

  testWidgets('a seção mostra contagem, situação e botões', (tester) async {
    await abrir(tester);

    expect(find.text('7 inscritos'), findsOneWidget);
    expect(find.text('Aberta'), findsOneWidget);
    expect(find.text('UNIFOR-MG'), findsOneWidget);
    expect(find.text('Conduzir trajeto'), findsOneWidget);
    expect(find.text('Ver inscritos'), findsOneWidget);
    expect(find.text('Fechar agora'), findsOneWidget);
    expect(find.byTooltip('Apagar lista'), findsOneWidget);
  });
}

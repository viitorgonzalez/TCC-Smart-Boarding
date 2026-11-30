import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/reports/screens/report_detail_screen.dart';

import '../support/fake_http.dart';

/// Guarda a tela do admin: o que ela mostra (e-mail, direção, marca de
/// "Incluído pelo admin", sem veículos — seção 5.1.10) não pode mudar
/// quando as seções forem compartilhadas com a tela do aluno.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('detalhe do admin mostra e-mail, direção e inclusão pelo admin', (
    tester,
  ) async {
    final http = await installFakeHttp(token: 'jwt');
    http.on(
      'GET',
      '/api/reports/r1',
      body: {
        'data': {
          'id': 'r1',
          'dailyListId': 'l1',
          'listDate': '2026-10-14',
          'routeName': 'Rota Universitária',
          'totalEntries': 2,
          'generatedAt': '2026-10-14T16:00:00',
          'snapshotData': jsonEncode([
            {
              'fullName': 'Ana Souza',
              'email': 'ana@edu.unifor.br',
              'tripType': 'ROUND_TRIP',
              'addedByAdmin': 'true',
            },
            {
              'fullName': 'Bia Lima',
              'email': 'bia@edu.unifor.br',
              'tripType': 'TO_CAMPUS',
              'addedByAdmin': 'false',
            },
          ]),
          'proposedVehicles': jsonEncode([
            {'label': 'Van 01', 'capacity': '15'},
          ]),
          'capacityShortfall': 0,
        },
      },
    );

    await tester.pumpWidget(
      const MaterialApp(home: ReportDetailScreen(reportId: 'r1')),
    );
    await tester.pumpAndSettle();

    expect(find.text('ana@edu.unifor.br'), findsOneWidget);
    expect(find.text('Ana Souza'), findsOneWidget);
    expect(find.byTooltip('Incluído pelo admin'), findsOneWidget);
    expect(find.text('Ida e volta: 1'), findsOneWidget);
    expect(find.text('Só ida: 1'), findsOneWidget);
    expect(find.text('Total de ida'), findsNothing);
    expect(find.textContaining('Total de ida'), findsOneWidget);
    expect(find.textContaining('Van 01'), findsNothing);
  });
}

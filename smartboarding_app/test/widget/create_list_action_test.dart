import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/lists/widgets/create_list_action.dart';

/// A suíte roda às 10:00 de Brasília (test/flutter_test_config.dart).
Future<void> tocarCriar(
  WidgetTester tester,
  String closeTime,
  void Function(String?) resposta,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              resposta(await pedirMotivoSeForaDoHorario(context, closeTime)),
          child: const Text('Criar lista de hoje'),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Criar lista de hoje'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('no horário, cria sem perguntar motivo', (tester) async {
    String? resultado;
    await tocarCriar(tester, '16:00:00', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsNothing);
    expect(resultado, '');
  });

  testWidgets('fora do horário, pede o motivo', (tester) async {
    String? resultado;
    await tocarCriar(tester, '09:00:00', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Ônibus extra hoje');
    await tester.tap(find.widgetWithText(FilledButton, 'Abrir lista'));
    await tester.pumpAndSettle();

    expect(resultado, 'Ônibus extra hoje');
  });

  testWidgets('fora do horário, cancelar não cria', (tester) async {
    String? resultado = 'não respondeu';
    await tocarCriar(tester, '09:00:00', (r) => resultado = r);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultado, isNull);
  });

  testWidgets('rota sem horário de fechamento não pede motivo', (tester) async {
    String? resultado;
    await tocarCriar(tester, '', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsNothing);
    expect(resultado, '');
  });
}

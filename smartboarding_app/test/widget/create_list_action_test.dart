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
  // Caso 'no horário, cria sem perguntar motivo' do teste 'criar lista pede motivo só fora do horário'.
  Future<void> noHorarioCriaSemPerguntarMotivo(WidgetTester tester) async {
    String? resultado;
    await tocarCriar(tester, '16:00:00', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsNothing);
    expect(resultado, '');
  }

  // Caso 'fora do horário, pede o motivo' do teste 'criar lista pede motivo só fora do horário'.
  Future<void> foraDoHorarioPedeOMotivo(WidgetTester tester) async {
    String? resultado;
    await tocarCriar(tester, '09:00:00', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Ônibus extra hoje');
    await tester.tap(find.widgetWithText(FilledButton, 'Abrir lista'));
    await tester.pumpAndSettle();

    expect(resultado, 'Ônibus extra hoje');
  }

  // Caso 'fora do horário, cancelar não cria' do teste 'criar lista pede motivo só fora do horário'.
  Future<void> foraDoHorarioCancelarNaoCria(WidgetTester tester) async {
    String? resultado = 'não respondeu';
    await tocarCriar(tester, '09:00:00', (r) => resultado = r);
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(resultado, isNull);
  }

  // Caso 'rota sem horário de fechamento não pede motivo' do teste 'criar lista pede motivo só fora do horário'.
  Future<void> rotaSemHorarioDeFechamentoNaoPedeMotivo(
    WidgetTester tester,
  ) async {
    String? resultado;
    await tocarCriar(tester, '', (r) => resultado = r);

    expect(find.byType(AlertDialog), findsNothing);
    expect(resultado, '');
  }

  testWidgets('criar lista pede motivo só fora do horário', (tester) async {
    await noHorarioCriaSemPerguntarMotivo(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await foraDoHorarioPedeOMotivo(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await foraDoHorarioCancelarNaoCria(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await rotaSemHorarioDeFechamentoNaoPedeMotivo(tester);
  });
}

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/core/utils/app_clock.dart';
import 'package:smartboarding_app/features/lists/models/daily_list_model.dart';

import '../flutter_test_config.dart';

// Quem decide se a lista aceita entrada é a API (`acceptingEntries`, a mesma
// regra que recusa a inscrição). O app só encerra sozinho, ao vivo, a lista
// normal cujo horário passa com a tela aberta. Relógio da suíte: 10:00.
DailyList lista({
  String status = 'OPEN',
  String? closeTime,
  bool? acceptingEntries,
}) => DailyList.fromJson({
  'id': 'lista-1',
  'routeId': 'rota-1',
  'routeName': 'Rota Universitária',
  'date': '2026-10-14',
  'status': status,
  'closeTime': closeTime,
  'totalEntries': 0,
  'acceptingEntries': ?acceptingEntries,
});

void avancarRelogio(Duration quanto) {
  relogioDoApp = Clock.fixed(instanteFixoDosTestes.add(quanto));
  addTearDown(() => relogioDoApp = Clock.fixed(instanteFixoDosTestes));
}

void main() {
  // Caso 'campoDaApiDecide' do teste 'quem decide é o campo acceptingEntries da API'.
  void campoDaApiDecide() {
    expect(
      lista(closeTime: '23:59:00', acceptingEntries: false).acceptsChanges,
      isFalse,
    );
    // Aberta pelo admin fora do horário: o closeTime vencido não barra.
    expect(
      lista(closeTime: '00:00:00', acceptingEntries: true).acceptsChanges,
      isTrue,
    );
  }

  // Caso 'semCampoFalhaFechado' do teste 'quem decide é o campo acceptingEntries da API'.
  void semCampoFalhaFechado() {
    expect(lista(closeTime: '23:59:00').acceptsChanges, isFalse);
  }

  // Caso 'lista fechada não aceita, mesmo com o campo verdadeiro' do teste 'quem decide é o campo acceptingEntries da API'.
  void listaFechadaNaoAceitaMesmoComOCampoVerdadeiro() {
    expect(
      lista(status: 'CLOSED', acceptingEntries: true).acceptsChanges,
      isFalse,
    );
  }

  test('quem decide é o campo acceptingEntries da API', () async {
    campoDaApiDecide();
    semCampoFalhaFechado();
    listaFechadaNaoAceitaMesmoComOCampoVerdadeiro();
  });

  test('listaNormalEncerraAoPassarDoHorario', () {
    final l = lista(closeTime: '10:30:00', acceptingEntries: true);
    expect(l.acceptsChanges, isTrue);
    expect(l.openedOutsideHours, isFalse);

    avancarRelogio(const Duration(minutes: 31));

    expect(l.acceptsChanges, isFalse);
  });

  test('reabertaNaoEncerraPeloHorario', () {
    final l = lista(closeTime: '09:00:00', acceptingEntries: true);

    expect(l.openedOutsideHours, isTrue);
    avancarRelogio(const Duration(hours: 5));
    expect(l.acceptsChanges, isTrue);
  });

  test('sem horário de fechamento vale o campo', () {
    expect(lista(acceptingEntries: true).acceptsChanges, isTrue);
    expect(lista(closeTime: '', acceptingEntries: true).acceptsChanges, isTrue);
    expect(lista(acceptingEntries: true).openedOutsideHours, isFalse);
  });

  test('horário inválido não derruba o parsing', () {
    expect(
      lista(closeTime: 'nao-e-hora', acceptingEntries: true).acceptsChanges,
      isTrue,
    );
  });
}

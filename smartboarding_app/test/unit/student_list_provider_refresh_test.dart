import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:smartboarding_app/core/utils/async_value.dart';
import 'package:smartboarding_app/features/lists/models/daily_list_model.dart';
import 'package:smartboarding_app/features/lists/models/list_with_enrollment.dart';
import 'package:smartboarding_app/features/lists/providers/student_list_provider.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';

class _ListServiceMock extends Mock implements ListService {}

DailyList lista({int total = 3, bool enrolled = false}) => DailyList.fromJson({
  'id': 'l1',
  'routeId': 'rota-1',
  'routeName': 'Rota Universitária',
  'date': '2026-10-14',
  'status': 'OPEN',
  'totalEntries': total,
  'enrolled': enrolled,
  'closeTime': '16:00:00',
});

List<ListWithEnrollment> dados(StudentListProvider p) =>
    (p.state as AsyncData<List<ListWithEnrollment>>).value;

void main() {
  late _ListServiceMock service;
  late StudentListProvider provider;

  Future<void> antesDeCadaCaso() async {
    service = _ListServiceMock();
    when(() => service.getTodayLists()).thenAnswer((_) async => [lista()]);
    provider = StudentListProvider(service)..setUserEmail('aluno@edu.br');
    await provider.load();
  }

  setUp(antesDeCadaCaso);

  // Caso 'refresh não passa por carregando' do teste 'refresh da lista do aluno sem piscar'.
  Future<void> refreshNaoPassaPorCarregando() async {
    final estados = <AsyncValue>[];
    provider.addListener(() => estados.add(provider.state));
    when(
      () => service.getTodayLists(),
    ).thenAnswer((_) async => [lista(total: 4)]);

    await provider.refresh();

    expect(estados.whereType<AsyncLoading>(), isEmpty);
  }

  // Caso 'refresh troca a contagem' do teste 'refresh da lista do aluno sem piscar'.
  Future<void> refreshTrocaAContagem() async {
    when(
      () => service.getTodayLists(),
    ).thenAnswer((_) async => [lista(total: 4)]);

    await provider.refresh();

    expect(dados(provider).single.list.totalEntries, 4);
  }

  // Caso 'falha no tique mantém os dados' do teste 'refresh da lista do aluno sem piscar'.
  Future<void> falhaNoTiqueMantemOsDados() async {
    when(() => service.getTodayLists()).thenThrow(Exception('sem rede'));

    await provider.refresh();

    expect(dados(provider).single.list.totalEntries, 3);
  }

  // Caso 'tique atrasado não desfaz a entrada' do teste 'refresh da lista do aluno sem piscar'.
  Future<void> tiqueAtrasadoNaoDesfazAEntrada() async {
    final tiqueLento = Completer<List<DailyList>>();
    when(() => service.getTodayLists()).thenAnswer((_) => tiqueLento.future);
    final tique = provider.refresh();

    when(
      () => service.addEntry('l1', tripType: 'ROUND_TRIP'),
    ).thenAnswer((_) async {});
    when(
      () => service.getTodayLists(),
    ).thenAnswer((_) async => [lista(total: 4, enrolled: true)]);
    await provider.enter('l1', 'ROUND_TRIP');

    tiqueLento.complete([lista(total: 3, enrolled: false)]);
    await tique;

    expect(dados(provider).single.isEnrolled, isTrue);
    expect(dados(provider).single.list.totalEntries, 4);
  }

  // Caso 'refresh sem dado ainda faz a carga normal' do teste 'refresh da lista do aluno sem piscar'.
  Future<void> refreshSemDadoAindaFazACargaNormal() async {
    // Sem dado na tela, o tique é a carga normal: sem sessão, o mesmo erro.
    final semDado = StudentListProvider(service);
    clearInteractions(service);

    await semDado.refresh();

    expect(semDado.state, isA<AsyncError>());
    verifyNever(() => service.getTodayLists());
  }

  test('refresh da lista do aluno sem piscar', () async {
    await refreshNaoPassaPorCarregando();
    await antesDeCadaCaso();
    await refreshTrocaAContagem();
    await antesDeCadaCaso();
    await falhaNoTiqueMantemOsDados();
    await antesDeCadaCaso();
    await tiqueAtrasadoNaoDesfazAEntrada();
    await antesDeCadaCaso();
    await refreshSemDadoAindaFazACargaNormal();
  });
}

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

  setUp(() async {
    service = _ListServiceMock();
    when(() => service.getTodayLists()).thenAnswer((_) async => [lista()]);
    provider = StudentListProvider(service)..setUserEmail('aluno@edu.br');
    await provider.load();
  });

  test('refresh não passa por carregando', () async {
    final estados = <AsyncValue>[];
    provider.addListener(() => estados.add(provider.state));
    when(
      () => service.getTodayLists(),
    ).thenAnswer((_) async => [lista(total: 4)]);

    await provider.refresh();

    expect(estados.whereType<AsyncLoading>(), isEmpty);
  });

  test('refresh troca a contagem', () async {
    when(
      () => service.getTodayLists(),
    ).thenAnswer((_) async => [lista(total: 4)]);

    await provider.refresh();

    expect(dados(provider).single.list.totalEntries, 4);
  });

  test('falha no tique mantém os dados', () async {
    when(() => service.getTodayLists()).thenThrow(Exception('sem rede'));

    await provider.refresh();

    expect(dados(provider).single.list.totalEntries, 3);
  });

  test('tique atrasado não desfaz a entrada', () async {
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
  });

  test('refresh sem dado ainda faz a carga normal', () async {
    // Sem dado na tela, o tique é a carga normal: sem sessão, o mesmo erro.
    final semDado = StudentListProvider(service);
    clearInteractions(service);

    await semDado.refresh();

    expect(semDado.state, isA<AsyncError>());
    verifyNever(() => service.getTodayLists());
  });
}

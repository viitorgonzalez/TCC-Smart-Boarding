import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartboarding_app/features/home/widgets/student_list_card.dart';
import 'package:smartboarding_app/features/lists/models/daily_list_model.dart';
import 'package:smartboarding_app/features/lists/models/list_with_enrollment.dart';

void main() {
  ListWithEnrollment listaAberta({
    bool inscrito = false,
    bool emTrajeto = false,
    MyTripTime? tempo,
  }) => ListWithEnrollment(
    list: DailyList(
      id: 'l1',
      routeId: 'r1',
      routeName: 'Rota Universitária de Formiga',
      date: '2026-09-25',
      status: 'OPEN',
      tripInProgress: emTrajeto,
      myTripTime: tempo,
      closeTime: null,
      totalEntries: 3,
      acceptingEntries: true,
    ),
    isEnrolled: inscrito,
  );

  Future<void> montar(
    WidgetTester tester, {
    required List<String> faltando,
    bool inscrito = false,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StudentListCard(
              item: listaAberta(inscrito: inscrito),
              missingProfile: faltando,
              onEnter: (_) {},
              onLeave: () {},
              onFixProfile: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // Caso 'perfil completo mostra o botao de entrar' do teste 'trava de perfil no card da lista'.
  Future<void> perfilCompletoMostraOBotaoDeEntrar(WidgetTester tester) async {
    await montar(tester, faltando: const []);

    expect(find.text('Entrar na lista'), findsOneWidget);
    expect(find.byKey(const Key('list_profile_warning')), findsNothing);
  }

  // Caso 'perfil incompleto troca o botao pelo aviso' do teste 'trava de perfil no card da lista'.
  Future<void> perfilIncompletoTrocaOBotaoPeloAviso(WidgetTester tester) async {
    await montar(tester, faltando: const ['Telefone', 'Endereço']);

    expect(find.text('Entrar na lista'), findsNothing);
    expect(find.byKey(const Key('list_profile_warning')), findsOneWidget);
  }

  // Caso 'o aviso nomeia os campos que faltam' do teste 'trava de perfil no card da lista'.
  Future<void> oAvisoNomeiaOsCamposQueFaltam(WidgetTester tester) async {
    await montar(tester, faltando: const ['Telefone', 'Endereço']);

    final aviso = find.byKey(const Key('list_profile_warning'));
    final textos = tester
        .widgetList<Text>(
          find.descendant(of: aviso, matching: find.byType(Text)),
        )
        .map((t) => t.data ?? '')
        .join(' ');

    expect(textos, contains('Telefone'));
    expect(textos, contains('Endereço'));
  }

  // Caso 'o aviso leva pro perfil' do teste 'trava de perfil no card da lista'.
  Future<void> oAvisoLevaProPerfil(WidgetTester tester) async {
    var foi = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StudentListCard(
              item: listaAberta(),
              missingProfile: const ['Telefone'],
              onEnter: (_) {},
              onLeave: () {},
              onFixProfile: () => foi = true,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    await tester.tap(find.byKey(const Key('list_profile_fix_button')));
    await tester.pumpAndSettle();

    expect(foi, isTrue);
  }

  testWidgets('trava de perfil no card da lista', (tester) async {
    await perfilCompletoMostraOBotaoDeEntrar(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await perfilIncompletoTrocaOBotaoPeloAviso(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await oAvisoNomeiaOsCamposQueFaltam(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await oAvisoLevaProPerfil(tester);
  });

  testWidgets('quem ja esta na lista ainda consegue sair', (tester) async {
    await montar(tester, faltando: const ['Telefone'], inscrito: true);

    expect(find.text('Sair da lista'), findsOneWidget);
    expect(find.byKey(const Key('list_profile_warning')), findsNothing);
  });

  Future<void> montarComTrajeto(
    WidgetTester tester, {
    required bool emTrajeto,
    VoidCallback? onFollow,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StudentListCard(
              item: listaAberta(emTrajeto: emTrajeto),
              missingProfile: const [],
              onEnter: (_) {},
              onLeave: () {},
              onFollowTrip: onFollow ?? () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // Caso 'trajeto parado nao oferece acompanhar' do teste 'acompanhar trajeto pelo card'.
  Future<void> trajetoParadoNaoOfereceAcompanhar(WidgetTester tester) async {
    await montarComTrajeto(tester, emTrajeto: false);

    expect(find.byKey(const Key('student_follow_trip')), findsNothing);
  }

  // Caso 'trajeto em andamento oferece acompanhar' do teste 'acompanhar trajeto pelo card'.
  Future<void> trajetoEmAndamentoOfereceAcompanhar(WidgetTester tester) async {
    await montarComTrajeto(tester, emTrajeto: true);

    expect(find.byKey(const Key('student_follow_trip')), findsOneWidget);
  }

  // Caso 'o botao leva pro acompanhamento' do teste 'acompanhar trajeto pelo card'.
  Future<void> oBotaoLevaProAcompanhamento(WidgetTester tester) async {
    var foi = false;
    await montarComTrajeto(tester, emTrajeto: true, onFollow: () => foi = true);

    await tester.tap(find.byKey(const Key('student_follow_trip')));
    await tester.pumpAndSettle();

    expect(foi, isTrue);
  }

  testWidgets('acompanhar trajeto pelo card', (tester) async {
    await trajetoParadoNaoOfereceAcompanhar(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await trajetoEmAndamentoOfereceAcompanhar(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await oBotaoLevaProAcompanhamento(tester);
  });

  Future<void> montarComTempo(WidgetTester tester, MyTripTime? tempo) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: StudentListCard(
              item: listaAberta(tempo: tempo),
              missingProfile: const [],
              onEnter: (_) {},
              onLeave: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pump();
  }

  // Caso 'mostra o tempo nomeando a instituicao' do teste 'tempo de viagem no card'.
  Future<void> mostraOTempoNomeandoAInstituicao(WidgetTester tester) async {
    await montarComTempo(
      tester,
      const MyTripTime(stopName: 'UNIFOR-MG', avgMinutes: 42),
    );

    expect(find.byKey(const Key('list_trip_time')), findsOneWidget);
    expect(find.textContaining('42 min'), findsOneWidget);
    expect(find.textContaining('UNIFOR-MG'), findsWidgets);
  }

  // Caso 'sem tempo calculado o card nao inventa numero' do teste 'tempo de viagem no card'.
  Future<void> semTempoCalculadoOCardNaoInventaNumero(
    WidgetTester tester,
  ) async {
    await montarComTempo(tester, null);

    expect(find.byKey(const Key('list_trip_time')), findsNothing);
    expect(find.textContaining('min até'), findsNothing);
  }

  // Caso 'avisa quando a parada nao e da instituicao dele' do teste 'tempo de viagem no card'.
  Future<void> avisaQuandoAParadaNaoEDaInstituicaoDele(
    WidgetTester tester,
  ) async {
    await montarComTempo(
      tester,
      const MyTripTime(stopName: 'IFMG', avgMinutes: 47, fallback: true),
    );

    expect(find.textContaining('não tem parada declarada'), findsOneWidget);
  }

  testWidgets('tempo de viagem no card', (tester) async {
    await mostraOTempoNomeandoAInstituicao(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await semTempoCalculadoOCardNaoInventaNumero(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await avisaQuandoAParadaNaoEDaInstituicaoDele(tester);
  });
}

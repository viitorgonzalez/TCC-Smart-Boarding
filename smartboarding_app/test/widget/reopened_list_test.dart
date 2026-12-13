import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartboarding_app/core/providers/auth_provider.dart';
import 'package:smartboarding_app/core/theme/app_theme.dart';
import 'package:smartboarding_app/features/home/student_home_screen.dart';
import 'package:smartboarding_app/features/home/widgets/student_list_card.dart';
import 'package:smartboarding_app/features/lists/models/daily_list_model.dart';
import 'package:smartboarding_app/features/lists/models/list_with_enrollment.dart';
import 'package:smartboarding_app/features/lists/providers/student_list_provider.dart';
import 'package:smartboarding_app/features/lists/services/list_service.dart';
import 'package:smartboarding_app/features/membership/providers/membership_provider.dart';
import 'package:smartboarding_app/features/profile/providers/me_provider.dart';

import '../support/fake_http.dart';

// Lista aberta pelo admin fora do horário (monografia 4.7.1): às 10:00 da
// suíte, o fechamento das 09:00 já passou, mas a API diz que aceita entrada.
// O app tem que mostrar o botão de entrar, não "Lista fechada".
const _foraDoHorario = {
  'id': 'l1',
  'routeId': 'rota-1',
  'routeName': 'Rota Universitária de Formiga',
  'date': '2026-10-14',
  'status': 'OPEN',
  'totalEntries': 3,
  'enrolled': false,
  'closeTime': '09:00:00',
  'acceptingEntries': true,
};

Future<void> _card(WidgetTester tester, Map<String, dynamic> json) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: StudentListCard(
            item: ListWithEnrollment(
              list: DailyList.fromJson(json),
              isEnrolled: false,
            ),
            missingProfile: const [],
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

Color? _corDoHorario(WidgetTester tester, String horario) =>
    tester.widget<Text>(find.text(horario)).style?.color;

void main() {
  // O horário de fechamento já passou: o rótulo grande diz "Fechou às", em
  // cinza como na lista fechada, e só a faixa de baixo conta que ainda aceita.
  // Caso 'listaReabertaMostraFechouAsEmCinza' do teste 'lista reaberta depois do horário'.
  Future<void> listaReabertaMostraFechouAsEmCinza(WidgetTester tester) async {
    await _card(tester, _foraDoHorario);

    expect(find.text('FECHOU ÀS'), findsOneWidget);
    expect(find.text('FECHA ÀS'), findsNothing);
    expect(_corDoHorario(tester, '09:00'), AppColors.textSecondary);
  }

  // Figura 5.3: lista aberta antes do horário continua "FECHA ÀS" em destaque.
  // Caso 'listaNoHorarioContinuaComoNaFigura53' do teste 'lista reaberta depois do horário'.
  Future<void> listaNoHorarioContinuaComoNaFigura53(WidgetTester tester) async {
    await _card(tester, {..._foraDoHorario, 'closeTime': '16:00:00'});

    expect(find.text('FECHA ÀS'), findsOneWidget);
    expect(_corDoHorario(tester, '16:00'), AppColors.deepTeal);
  }

  // Caso 'cardMostraEntrarNaListaReabertaDepoisDoHorario' do teste 'lista reaberta depois do horário'.
  Future<void> cardMostraEntrarNaListaReabertaDepoisDoHorario(
    WidgetTester tester,
  ) async {
    await _card(tester, _foraDoHorario);

    expect(find.text('Entrar na lista'), findsOneWidget);
    expect(
      find.text(
        'Aberta pelo admin fora do horário · aceita entradas até o fim do dia',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Inscrições encerradas'), findsNothing);
  }

  // Caso 'bannerDaHomeComListaReaberta' do teste 'lista reaberta depois do horário'.
  Future<void> bannerDaHomeComListaReaberta(WidgetTester tester) async {
    final http = await installFakeHttp(token: 'jwt-de-teste');
    http.on(
      'GET',
      '/api/me/routes',
      body: {
        'data': [
          {
            'id': 'rota-1',
            'name': 'Rota Universitária de Formiga',
            'isActive': true,
            'openTime': '05:00:00',
            'closeTime': '09:00:00',
            'createdAt': '2026-08-14T18:25:58',
          },
        ],
      },
    );
    http.on(
      'GET',
      '/api/lists/today',
      body: {
        'data': [_foraDoHorario],
      },
    );
    http.always(body: {'data': []});

    final membership = MembershipProvider();
    await tester.runAsync(membership.load);
    final lists = StudentListProvider(ListService());
    lists.setUserEmail('fernanda@edu.unifor.br');
    await tester.runAsync(lists.load);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthProvider()..init()),
          ChangeNotifierProvider.value(value: membership),
          ChangeNotifierProvider.value(value: lists),
          ChangeNotifierProvider(create: (_) => MeProvider()),
        ],
        // ignore: prefer_const_constructors
        child: MaterialApp(home: StudentHomeScreen()),
      ),
    );
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.text('Você ainda não entrou'), findsOneWidget);
    expect(find.text('Lista fechada'), findsNothing);
  }

  testWidgets('lista reaberta depois do horário', (tester) async {
    await listaReabertaMostraFechouAsEmCinza(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await listaNoHorarioContinuaComoNaFigura53(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await cardMostraEntrarNaListaReabertaDepoisDoHorario(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await bannerDaHomeComListaReaberta(tester);
  });
}

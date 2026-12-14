import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:smartboarding_app/core/providers/auth_provider.dart';
import 'package:smartboarding_app/core/theme/app_theme.dart';
import 'package:smartboarding_app/core/widgets/student_sheet.dart';
import 'package:smartboarding_app/features/users/models/student_profile_model.dart';
import 'package:smartboarding_app/features/users/widgets/student_profile_card.dart';

import '../support/fake_http.dart';
import '../support/pump_until.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final perfil = StudentProfile(
    id: 'aluno-1',
    fullName: 'Ana Oliveira',
    email: 'ana@edu.unifor.br',
    phone: '37999990000',
    address: 'Rua das Flores, 45',
    birthDate: '2004-03-12',
    course: 'Ciência da Computação',
    institution: 'UNIFOR-MG',
    isActive: false,
    role: 'STUDENT',
    recentAttendance: const ['2026-09-01', '2026-09-02'],
    statusHistory: const [
      StatusChange(
        action: 'DEACTIVATED',
        adminName: 'System Administrator',
        at: '2026-09-08T14:00:00',
      ),
    ],
  );

  Widget wrap(Widget child) => MaterialApp(
    theme: AppTheme.light,
    home: Scaffold(body: child),
  );

  testWidgets('card mostra contato, mas nunca senha', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: perfil,
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('@'), findsWidgets);
    expect(find.textContaining('Rua'), findsOneWidget);
    expect(find.textContaining(r'$2a$'), findsNothing);
    expect(find.textContaining('senha'), findsNothing);
  });

  testWidgets('card mostra quem mudou o status e quando', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: perfil,
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Desativado por System Administrator'),
      findsOneWidget,
    );
  });

  testWidgets('alternar o switch avisa quem abriu o card', (tester) async {
    bool? recebido;
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: perfil,
          onToggle: (v) => recebido = v,
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();

    expect(recebido, isTrue);
  });

  testWidgets('conta inativa aparece como inativa', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: perfil,
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Inativo'), findsOneWidget);
  });

  testWidgets('ficha mostra contato e nascimento formatado', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentProfileBody(
            profile: perfil,
            onToggle: (_) {},
            onToggleRole: () {},
            ehAPropriaConta: false,
            ehUltimoAdmin: false,
          ),
        ),
      ),
    );

    expect(find.text('ana@edu.unifor.br'), findsOneWidget);
    expect(find.text('37999990000'), findsOneWidget);
    expect(find.text('Rua das Flores, 45'), findsOneWidget);
    expect(find.text('12/03/2004'), findsOneWidget);
  });

  testWidgets('campo ausente nao vira linha vazia', (tester) async {
    final semContato = StudentProfile(
      id: 'aluno-2',
      fullName: 'Bruno Silva',
      isActive: true,
      role: 'STUDENT',
      email: 'bruno@edu.unifor.br',
      phone: '   ',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StudentProfileBody(
            profile: semContato,
            onToggle: (_) {},
            onToggleRole: () {},
            ehAPropriaConta: false,
            ehUltimoAdmin: false,
          ),
        ),
      ),
    );

    expect(find.text('bruno@edu.unifor.br'), findsOneWidget);
    expect(find.byIcon(Icons.phone_outlined), findsNothing);
    expect(find.byIcon(Icons.place_outlined), findsNothing);
    expect(find.byIcon(Icons.cake_outlined), findsNothing);
  });

  StudentProfile comPapel(String role, {bool ativa = true}) => StudentProfile(
    id: perfil.id,
    fullName: perfil.fullName,
    email: perfil.email,
    phone: perfil.phone,
    address: perfil.address,
    birthDate: perfil.birthDate,
    course: perfil.course,
    institution: perfil.institution,
    isActive: ativa,
    role: role,
    recentAttendance: perfil.recentAttendance,
    statusHistory: perfil.statusHistory,
  );

  testWidgets('a propria conta nao oferece troca de papel', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('ADMIN'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: true,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile_role_action')), findsNothing);
  });

  testWidgets('conta de aluno oferece promover', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('STUDENT'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('profile_role_action')), findsOneWidget);
    expect(find.text('Tornar administrador'), findsOneWidget);
  });

  testWidgets('conta desativada nao oferece promover', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('STUDENT', ativa: false),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isFalse);
  });

  // Caso 'ultimo admin nao pode ser rebaixado' do teste 'último admin não pode ser rebaixado pela ficha'.
  Future<void> ultimoAdminNaoPodeSerRebaixado(WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('ADMIN'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isFalse);
  }

  // Caso 'admin com outro admin na lista pode ser rebaixado' do teste 'último admin não pode ser rebaixado pela ficha'.
  Future<void> adminComOutroAdminNaListaPodeSerRebaixado(
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('ADMIN'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isTrue);
  }

  testWidgets('último admin não pode ser rebaixado pela ficha', (tester) async {
    await ultimoAdminNaoPodeSerRebaixado(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await adminComOutroAdminNaListaPodeSerRebaixado(tester);
  });

  testWidgets('admin ativo nao pode ser desativado pela ficha', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('ADMIN'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final switchTile = tester.widget<SwitchListTile>(
      find.byKey(const Key('profile_active_switch')),
    );
    expect(switchTile.onChanged, isNull);
    expect(
      find.text('Remova o acesso de administrador antes de desativar.'),
      findsOneWidget,
    );
  });

  testWidgets('admin inativo ainda pode ser reativado', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('ADMIN', ativa: false),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final switchTile = tester.widget<SwitchListTile>(
      find.byKey(const Key('profile_active_switch')),
    );
    expect(switchTile.onChanged, isNotNull);
  });

  testWidgets('aluno ativo segue podendo ser desativado', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('STUDENT'),
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final switchTile = tester.widget<SwitchListTile>(
      find.byKey(const Key('profile_active_switch')),
    );
    expect(switchTile.onChanged, isNotNull);
    expect(
      find.text('A mudança fica registrada com seu nome e a hora.'),
      findsOneWidget,
    );
  });

  Future<FakeHttpAdapter> abrirFicha(
    WidgetTester tester, {
    required int admins,
    int status = 200,
    VoidCallback? onChanged,
    String? routeId,
  }) async {
    final http = await installFakeHttp(token: 'jwt-de-teste');
    http.on(
      'GET',
      '/api/users/admin-1/profile',
      body: {
        'data': {
          'id': 'admin-1',
          'fullName': 'Admin Um',
          'email': 'admin1@edu.unifor.br',
          'isActive': true,
          'role': 'ADMIN',
          'recentAttendance': [],
          'statusHistory': [],
        },
      },
    );
    http.on(
      'GET',
      '/api/users/admins/count',
      status: status,
      body: {
        'data': {'count': admins},
      },
    );

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          home: Scaffold(
            body: StudentProfileSheet(
              userId: 'admin-1',
              onChanged: onChanged,
              routeId: routeId,
              routeName: routeId == null ? null : 'Rota Universitária',
            ),
          ),
        ),
      ),
    );
    final state = tester.state<StudentProfileSheetState>(
      find.byType(StudentProfileSheet),
    );
    var pronto = false;
    state.carregado.then((_) => pronto = true);
    await pumpUntil(
      tester,
      () => pronto,
      describe: 'a ficha terminar as buscas do initState',
    );

    return http;
  }

  // Caso 'um admin so: rebaixar fica desabilitado' do teste 'rebaixar depende de haver outro admin'.
  Future<void> umAdminSoRebaixarFicaDesabilitado(WidgetTester tester) async {
    await abrirFicha(tester, admins: 1);

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isFalse);
  }

  // Caso 'dois admins: rebaixar fica habilitado' do teste 'rebaixar depende de haver outro admin'.
  Future<void> doisAdminsRebaixarFicaHabilitado(WidgetTester tester) async {
    await abrirFicha(tester, admins: 2);

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isTrue);
  }

  // Caso 'a contagem de admins falha: rebaixar continua habilitado' do teste 'rebaixar depende de haver outro admin'.
  Future<void> aContagemDeAdminsFalhaRebaixarContinuaHabilitado(
    WidgetTester tester,
  ) async {
    await abrirFicha(tester, admins: 0, status: 500);

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isTrue);
  }

  // Caso 'a ficha nunca baixa a tabela de usuários pra contar admins' do teste 'rebaixar depende de haver outro admin'.
  Future<void> aFichaNuncaBaixaATabelaDeUsuariosPraContarAdmins(
    WidgetTester tester,
  ) async {
    final http = await abrirFicha(tester, admins: 2);

    expect(http.requests.map((r) => r.path), isNot(contains('/api/users')));
    expect(
      http.requests.map((r) => r.path),
      contains('/api/users/admins/count'),
    );
  }

  testWidgets('rebaixar depende de haver outro admin', (tester) async {
    await umAdminSoRebaixarFicaDesabilitado(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await doisAdminsRebaixarFicaHabilitado(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await aContagemDeAdminsFalhaRebaixarContinuaHabilitado(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    await aFichaNuncaBaixaATabelaDeUsuariosPraContarAdmins(tester);
  });

  // Caso 'mudar o papel avisa quem abriu a folha' do teste 'mudar o papel só avisa quem abriu a folha quando o backend aceita'.
  Future<void> mudarOPapelAvisaQuemAbriuAFolha(WidgetTester tester) async {
    var avisou = false;
    final http = await abrirFicha(
      tester,
      admins: 2,
      onChanged: () => avisou = true,
    );
    http.on(
      'PATCH',
      '/api/users/admin-1/role',
      body: {
        'data': {
          'id': 'admin-1',
          'fullName': 'Admin Um',
          'email': 'admin1@edu.unifor.br',
          'isActive': true,
          'role': 'STUDENT',
          'recentAttendance': [],
          'statusHistory': [],
        },
      },
    );

    await tester.tap(find.byKey(const Key('profile_role_action')));
    await pumpUntil(
      tester,
      () => avisou,
      describe: 'o aviso de mudança de papel',
    );

    expect(avisou, isTrue);
  }

  // Caso 'papel recusado pelo backend não avisa mudança' do teste 'mudar o papel só avisa quem abriu a folha quando o backend aceita'.
  Future<void> papelRecusadoPeloBackendNaoAvisaMudanca(
    WidgetTester tester,
  ) async {
    var avisou = false;
    final http = await abrirFicha(
      tester,
      admins: 2,
      onChanged: () => avisou = true,
    );
    http.on(
      'PATCH',
      '/api/users/admin-1/role',
      status: 400,
      body: {
        'error': {
          'code': 'LAST_ADMIN',
          'message': 'Este é o único administrador.',
        },
      },
    );

    await tester.tap(find.byKey(const Key('profile_role_action')));
    await pumpUntil(
      tester,
      () => http.requests.any((r) => r.method == 'PATCH'),
      describe: 'o PATCH de papel',
    );

    expect(avisou, isFalse);
  }

  testWidgets(
    'mudar o papel só avisa quem abriu a folha quando o backend aceita',
    (tester) async {
      await mudarOPapelAvisaQuemAbriuAFolha(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      tester.view.reset();
      await papelRecusadoPeloBackendNaoAvisaMudanca(tester);
    },
  );

  // Ficha aberta a partir de "Alunos da rota": o admin pode tirar o aluno
  // daquela rota. Aberta de outro lugar (lista, Usuários), a ação não aparece.
  testWidgets('remover da rota só aparece na ficha aberta pela rota', (
    tester,
  ) async {
    await abrirFicha(tester, admins: 2);
    expect(find.byKey(const Key('profile_remove_from_route')), findsNothing);

    // Aberta pela rota, numa folha de verdade e com a rede lenta: a folha
    // fica travada enquanto o DELETE não volta e fecha sozinha no sucesso,
    // avisando quem abriu (a lista "Alunos da rota" recarrega).
    await tester.pumpWidget(const SizedBox.shrink());
    tester.view.reset();
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 1;
    final http = await abrirFicha(tester, admins: 2);
    http.on('DELETE', '/api/routes/rota-1/members/admin-1', body: {});
    final rede = Completer<void>();
    http.segurar = (r) => r.method == 'DELETE' ? rede.future : Future.value();
    bool? mudou;
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () async => mudou = await showStudentProfile(
                  context,
                  'admin-1',
                  routeId: 'rota-1',
                  routeName: 'Rota Universitária',
                ),
                child: const Text('abrir'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('abrir'));
    final acao = find.byKey(const Key('profile_remove_from_route'));
    await pumpUntil(
      tester,
      () => acao.evaluate().isNotEmpty,
      describe: 'a ficha carregar',
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(acao);
    await tester.tap(acao);
    await tester.pumpAndSettle();
    expect(find.text('Remover da rota?'), findsOneWidget);
    expect(
      find.text(
        'Admin Um sai da Rota Universitária. '
        'Para voltar, precisa de um código de acesso válido.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Remover'));
    await pumpUntil(
      tester,
      () => http.requests.any((r) => r.method == 'DELETE'),
      describe: 'o DELETE sair',
    );
    expect(find.byType(StudentProfileSheet), findsOneWidget);
    expect(tester.widget<ListTile>(acao).enabled, isFalse);

    rede.complete();
    await pumpUntil(
      tester,
      () => mudou != null,
      describe: 'a folha fechar depois do sucesso',
    );
    expect(mudou, isTrue);
    await tester.pumpAndSettle();
    expect(find.byType(StudentProfileSheet), findsNothing);
    expect(
      http.requests.where(
        (r) =>
            r.method == 'DELETE' &&
            r.path == '/api/routes/rota-1/members/admin-1',
      ),
      hasLength(1),
    );
  });

  testWidgets('a folha nao fecha enquanto grava', (tester) async {
    await tester.pumpWidget(
      wrap(
        StudentProfileBody(
          profile: comPapel('STUDENT'),
          busy: true,
          onToggle: (_) {},
          onToggleRole: () {},
          ehAPropriaConta: false,
          ehUltimoAdmin: false,
        ),
      ),
    );
    await tester.pumpAndSettle();

    final tile = tester.widget<ListTile>(
      find.byKey(const Key('profile_role_action')),
    );
    expect(tile.enabled, isFalse, reason: 'ocupado desabilita a acao');
  });
}

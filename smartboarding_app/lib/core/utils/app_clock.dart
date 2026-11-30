import 'package:clock/clock.dart';

/// Relógio do app: toda leitura de "agora" passa por aqui.
///
/// Em produção é o relógio do sistema. A suíte de testes troca por um relógio
/// fixo em `test/flutter_test_config.dart` — com o relógio real, a mesma
/// árvore cobria linhas diferentes conforme o horário da run, e o gate de
/// cobertura (que reprova qualquer queda) dava vermelho falso.
Clock relogioDoApp = const Clock();

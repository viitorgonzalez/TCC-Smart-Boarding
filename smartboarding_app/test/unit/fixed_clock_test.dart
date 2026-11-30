import 'package:smartboarding_app/core/utils/app_clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../flutter_test_config.dart' show instanteFixoDosTestes;

// A cobertura do app entra num gate que reprova qualquer queda. Se o codigo
// que le a hora rodasse com o relogio real, a mesma arvore cobriria linhas
// diferentes conforme o horario da run.
void main() {
  test('a suite roda com o relogio fixo', () {
    expect(relogioDoApp.now(), instanteFixoDosTestes);
    expect(DateTime.now(), isNot(instanteFixoDosTestes));
  });
}

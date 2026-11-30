import 'dart:async';

import 'package:clock/clock.dart';
import 'package:smartboarding_app/core/utils/app_clock.dart';

/// Instante em que toda a suíte "acontece": quarta, 14/10/2026, 10:00 em
/// Brasília (13:00 UTC). Ver `relogioDoApp`.
final instanteFixoDosTestes = DateTime.utc(2026, 10, 14, 13);

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  relogioDoApp = Clock.fixed(instanteFixoDosTestes);
  await testMain();
}

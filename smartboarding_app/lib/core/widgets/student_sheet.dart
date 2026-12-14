import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import '../../features/users/widgets/student_profile_card.dart';

/// Abre a ficha do aluno. Com [routeId] (aberta a partir de "Alunos da
/// rota"), a ficha também oferece tirar o aluno dessa rota.
Future<bool> showStudentProfile(
  BuildContext context,
  String userId, {
  String? routeId,
  String? routeName,
}) async {
  var changed = false;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => StudentProfileSheet(
      userId: userId,
      onChanged: () => changed = true,
      routeId: routeId,
      routeName: routeName,
    ),
  );
  return changed;
}

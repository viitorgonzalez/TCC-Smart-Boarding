import 'package:flutter/material.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/reason_dialog.dart';

/// Antes de criar a lista de hoje: se o horário de fechamento da rota já
/// passou, a criação é uma abertura fora do horário (seção 4.7.1) e precisa
/// de motivo, que vai no aviso aos alunos.
///
/// Devolve `''` quando está no horário (não precisa de motivo), o motivo
/// digitado quando está fora, ou `null` se o admin cancelou.
Future<String?> pedirMotivoSeForaDoHorario(
  BuildContext context,
  String? closeTime,
) async {
  final foraDoHorario =
      parseTimeOfDay(closeTime) != null &&
      timeUntilListClose(closeTime) == null;
  if (!foraDoHorario) return '';
  return showReasonDialog(
    context,
    title: 'Abrir lista fora do horário',
    message:
        'O horário de fechamento desta rota já passou. Os alunos vão '
        'receber um aviso com o motivo.',
    hint: 'Ex.: ônibus extra no fim da tarde',
    confirmLabel: 'Abrir lista',
  );
}

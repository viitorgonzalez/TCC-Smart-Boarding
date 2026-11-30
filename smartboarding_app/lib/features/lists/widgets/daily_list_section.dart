import 'dart:async';

import 'package:flutter/material.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/app_clock.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/loading_card.dart';
import '../../../core/widgets/reason_dialog.dart';
import '../../../core/widgets/snackbar_utils.dart';
import '../../routes/services/route_service.dart';
import 'daily_list_schedule_card.dart';
import 'create_list_action.dart';
import 'daily_list_card.dart';
import 'no_list_today_card.dart';
import '../models/daily_list_model.dart';
import '../services/list_service.dart';
import 'schedule_picker_dialog.dart';

class DailyListSection extends StatefulWidget {
  final String routeId;
  final String? openTime;
  final String? closeTime;

  final ValueChanged<({String openTime, String closeTime})> onScheduleChanged;

  /// Só para testes; o padrão é o serviço real.
  final ListService? service;

  /// Mesmo intervalo do acompanhamento do trajeto (RF07).
  static const pollInterval = Duration(seconds: 20);

  const DailyListSection({
    super.key,
    required this.routeId,
    required this.onScheduleChanged,
    this.openTime,
    this.closeTime,
    this.service,
  });

  @override
  State<DailyListSection> createState() => _DailyListSectionState();
}

class _DailyListSectionState extends State<DailyListSection> {
  late final ListService _service = widget.service ?? ListService();
  final _routeService = RouteService();
  DailyList? _list;
  bool _loading = true;

  Timer? _timer;

  /// Sobe a cada busca; resposta de uma busca que não é mais a última é
  /// descartada (um tique atrasado não desfaz o fechar/reabrir do admin).
  int _geracao = 0;

  @override
  void initState() {
    super.initState();
    _reload(mostrarCarregando: true);
    _timer = Timer.periodic(
      DailyListSection.pollInterval,
      (_) => _reload(silencioso: true),
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// [silencioso]: tique do polling (RF07) — falha mantém o card e não
  /// mostra snackbar; o próximo tique tenta de novo.
  Future<void> _reload({
    bool mostrarCarregando = false,
    bool silencioso = false,
  }) async {
    final geracao = ++_geracao;
    if (mostrarCarregando) setState(() => _loading = true);
    try {
      final lists = await _service.getListsByDate(relogioDoApp.now());
      if (!mounted || geracao != _geracao) return;
      setState(() {
        _list = lists.where((l) => l.routeId == widget.routeId).firstOrNull;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || geracao != _geracao) return;
      setState(() => _loading = false);
      if (!silencioso) showErrorSnackBar(context, AppException.fromError(e));
    }
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    try {
      await action();
      if (mounted) showSuccessSnackBar(context, success);
      await _reload();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException.fromError(e));
    }
  }

  Future<void> _createList() async {
    final reason = await pedirMotivoSeForaDoHorario(context, widget.closeTime);
    if (reason == null || !mounted) return;
    final hoje = relogioDoApp.now();
    await _run(
      () => _service.createList(widget.routeId, hoje, reason: reason),
      'Lista criada',
    );
  }

  Future<void> _toggleStatus(DailyList list) async {
    final closing = list.isOpen;
    final reason = await showReasonDialog(
      context,
      title: closing ? 'Fechar a lista agora?' : 'Reabrir a lista?',
      message: closing
          ? 'Fora do horário configurado. Todos os alunos da rota recebem um '
                'aviso com o motivo.'
          : 'Os alunos da rota recebem um aviso com o motivo.',
      hint: 'Ex.: ônibus quebrou, sem viagem hoje.',
      confirmLabel: closing ? 'Fechar e avisar' : 'Reabrir e avisar',
    );
    if (reason == null) return;
    await _run(
      () =>
          _service.setListStatus(list.id, closing ? 'CLOSED' : 'OPEN', reason),
      closing
          ? 'Lista fechada e alunos avisados'
          : 'Lista reaberta e alunos avisados',
    );
  }

  Future<void> _editSchedule() async {
    final picked = await showDialog<({TimeOfDay open, TimeOfDay close})>(
      context: context,
      builder: (_) => SchedulePickerDialog(
        openTime:
            _asTimeOfDay(widget.openTime) ??
            const TimeOfDay(hour: 0, minute: 0),
        closeTime:
            _asTimeOfDay(widget.closeTime) ??
            const TimeOfDay(hour: 16, minute: 0),
      ),
    );
    if (picked == null || !mounted) return;

    final reason = await showReasonDialog(
      context,
      title: 'Mudar o horário da lista?',
      message:
          'A lista passa a abrir às ${picked.open.format(context)} e fechar às '
          '${picked.close.format(context)}. Todos os alunos da rota são avisados.',
      hint: 'Ex.: horário de aula mudou neste semestre.',
      confirmLabel: 'Salvar e avisar',
    );
    if (reason == null) return;

    final open = _asApiTime(picked.open);
    final close = _asApiTime(picked.close);
    await _run(() async {
      await _routeService.updateSchedule(
        widget.routeId,
        openTime: open,
        closeTime: close,
        reason: reason,
      );
      widget.onScheduleChanged((openTime: open, closeTime: close));
    }, 'Horário atualizado e alunos avisados');
  }

  Future<void> _delete(DailyList list) async {
    final confirmed = await confirmDestructive(
      context,
      title: 'Apagar a lista de hoje?',
      message:
          'As inscrições vão junto. Só funciona enquanto a lista não tiver '
          'relatório gerado.',
      confirmLabel: 'Apagar',
    );
    if (!confirmed) return;
    await _run(() => _service.deleteList(list.id), 'Lista apagada');
  }

  static TimeOfDay? _asTimeOfDay(String? raw) {
    final parsed = parseTimeOfDay(raw);
    return parsed == null
        ? null
        : TimeOfDay(hour: parsed.hour, minute: parsed.minute);
  }

  static String _asApiTime(TimeOfDay t) =>
      '${t.hour.toString().padLeft(2, '0')}:'
      '${t.minute.toString().padLeft(2, '0')}:00';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DailyListScheduleCard(
          openTime: widget.openTime,
          closeTime: widget.closeTime,
          onEdit: _editSchedule,
        ),
        const SizedBox(height: 12),
        if (_loading) const LoadingCard() else _listCard(),
      ],
    );
  }

  Widget _listCard() {
    final list = _list;
    if (list == null) {
      return NoListTodayCard(onCreate: _createList);
    }

    return DailyListCard(
      list: list,
      onToggleStatus: () => _toggleStatus(list),
      onDelete: () => _delete(list),
      onEntriesClosed: _reload,
    );
  }
}

import 'package:flutter/material.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/async_value.dart';
import '../models/daily_list_model.dart';
import '../models/list_with_enrollment.dart';
import '../services/list_service.dart';

class StudentListProvider extends ChangeNotifier {
  final ListService _service;
  String _userEmail = '';

  AsyncValue<List<ListWithEnrollment>> _state = const AsyncLoading();
  AsyncValue<List<ListWithEnrollment>> get state => _state;

  StudentListProvider(this._service);

  void setUserEmail(String email) {
    if (_userEmail == email) return;
    _userEmail = email;
    if (email.isNotEmpty) load();
  }

  /// Sobe a cada busca. Resposta de uma busca que não é mais a última é
  /// descartada: um tique de polling que chega depois de o aluno entrar ou
  /// sair não pode sobrescrever o dado novo com o velho.
  int _geracao = 0;

  Future<void> load() async {
    if (_userEmail.isEmpty) {
      _state = const AsyncError('Sessão sem e-mail. Entre novamente.');
      notifyListeners();
      return;
    }
    final geracao = ++_geracao;
    _state = const AsyncLoading();
    notifyListeners();
    try {
      final lists = await _service.getTodayLists();
      if (geracao != _geracao) return;
      _state = AsyncData(_comInscricao(lists));
    } catch (e) {
      if (geracao != _geracao) return;
      _state = AsyncError(AppException.fromError(e));
    }
    notifyListeners();
  }

  /// Recarga do polling (RF07): sem passar por carregando e sem trocar o
  /// dado por erro quando a rede falha. Sem dado ainda, é a carga normal.
  Future<void> refresh() async {
    if (_state is! AsyncData) return load();
    final geracao = ++_geracao;
    try {
      final lists = await _service.getTodayLists();
      if (geracao != _geracao) return;
      _state = AsyncData(_comInscricao(lists));
      notifyListeners();
    } catch (_) {
      // Mantém o último dado; o próximo tique tenta de novo.
    }
  }

  static List<ListWithEnrollment> _comInscricao(List<DailyList> lists) => lists
      .map(
        (l) => ListWithEnrollment(
          list: l,
          isEnrolled: l.enrolled,
          tripType: l.tripType,
        ),
      )
      .toList();

  Future<void> enter(String listId, String tripType) async {
    await _service.addEntry(listId, tripType: tripType);
    await load();
  }

  Future<void> leave(String listId) async {
    await _service.removeEntry(listId);
    await load();
  }
}

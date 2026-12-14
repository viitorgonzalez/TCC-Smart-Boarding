import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/providers/auth_provider.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/loading_card.dart';
import '../../../core/widgets/snackbar_utils.dart';
import '../models/student_profile_model.dart';
import '../services/user_service.dart';
import 'student_profile_body.dart';

export 'student_profile_body.dart';

class StudentProfileSheet extends StatefulWidget {
  final String userId;

  final VoidCallback? onChanged;

  /// Rota de onde a ficha foi aberta ("Alunos da rota"). Com ela, a ficha
  /// oferece tirar o aluno dessa rota.
  final String? routeId;
  final String? routeName;

  const StudentProfileSheet({
    super.key,
    required this.userId,
    this.onChanged,
    this.routeId,
    this.routeName,
  });

  @override
  State<StudentProfileSheet> createState() => StudentProfileSheetState();
}

class StudentProfileSheetState extends State<StudentProfileSheet> {
  final _service = UserService();
  StudentProfile? _profile;
  bool _busy = false;
  int? _adminCount;

  @visibleForTesting
  late final Future<void> carregado;

  @override
  void initState() {
    super.initState();
    carregado = Future.wait([_load(), _loadAdminCount()]);
  }

  Future<void> _load() async {
    try {
      final p = await _service.getProfile(widget.userId);
      if (mounted) setState(() => _profile = p);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException.fromError(e));
    }
  }

  Future<void> _loadAdminCount() async {
    try {
      final count = await _service.getAdminCount();
      if (mounted) setState(() => _adminCount = count);
    } catch (_) {}
  }

  Future<void> _toggle(bool active) async {
    setState(() => _busy = true);
    try {
      final p = await _service.setActive(widget.userId, active);
      widget.onChanged?.call();
      if (!mounted) return;
      setState(() => _profile = p);
      showSuccessSnackBar(
        context,
        active ? 'Aluno reativado' : 'Aluno desativado',
      );
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException.fromError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleRole() async {
    final atual = _profile;
    if (atual == null) return;
    final novoPapel = atual.role == 'ADMIN' ? 'STUDENT' : 'ADMIN';
    setState(() => _busy = true);
    try {
      final p = await _service.setRole(widget.userId, novoPapel);
      widget.onChanged?.call();
      if (!mounted) return;
      setState(() => _profile = p);
      showSuccessSnackBar(
        context,
        novoPapel == 'ADMIN'
            ? 'Acesso de administrador concedido'
            : 'Acesso de administrador removido',
      );
      await _loadAdminCount();
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException.fromError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _removeFromRoute() async {
    final profile = _profile;
    final routeId = widget.routeId;
    if (profile == null || routeId == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remover da rota?'),
        content: Text(
          '${profile.fullName} sai da ${widget.routeName ?? 'rota'}. '
          'Para voltar, precisa de um código de acesso válido.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Remover'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await _service.removeFromRoute(routeId, widget.userId);
      widget.onChanged?.call();
      if (!mounted) return;
      showSuccessSnackBar(context, 'Removido da rota');
      // pop explícito: o PopScope ainda está travado por _busy, e um
      // maybePop aqui seria vetado e deixaria a ficha aberta.
      Navigator.pop(context);
    } catch (e) {
      if (mounted) showErrorSnackBar(context, AppException.fromError(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = _profile;
    final meuEmail = context.watch<AuthProvider>().token?.email;
    final ehAPropriaConta = profile != null && profile.email == meuEmail;
    final ehUltimoAdmin =
        profile != null &&
        profile.role == 'ADMIN' &&
        _adminCount != null &&
        _adminCount! <= 1;
    return PopScope(
      canPop: !_busy,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: profile == null
            ? const LoadingCard()
            : StudentProfileBody(
                profile: profile,
                busy: _busy,
                onToggle: _toggle,
                onToggleRole: _toggleRole,
                ehAPropriaConta: ehAPropriaConta,
                ehUltimoAdmin: ehUltimoAdmin,
                onRemoveFromRoute: widget.routeId == null
                    ? null
                    : _removeFromRoute,
              ),
      ),
    );
  }
}

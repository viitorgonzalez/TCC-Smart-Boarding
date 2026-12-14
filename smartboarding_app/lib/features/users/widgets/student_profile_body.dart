import 'package:flutter/material.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/status_pill.dart';
import '../models/student_profile_model.dart';
import 'profile_info_rows.dart';

class StudentProfileBody extends StatelessWidget {
  final StudentProfile profile;
  final bool busy;
  final ValueChanged<bool> onToggle;
  final VoidCallback onToggleRole;
  final bool ehAPropriaConta;
  final bool ehUltimoAdmin;

  /// Só vem quando a ficha foi aberta a partir de uma rota.
  final VoidCallback? onRemoveFromRoute;

  const StudentProfileBody({
    super.key,
    required this.profile,
    required this.onToggle,
    required this.onToggleRole,
    required this.ehAPropriaConta,
    required this.ehUltimoAdmin,
    this.busy = false,
    this.onRemoveFromRoute,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cannotDeactivate = profile.role == 'ADMIN' && profile.isActive;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            InitialsAvatar(
              text: profile.fullName.isNotEmpty
                  ? profile.fullName[0].toUpperCase()
                  : '?',
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(profile.fullName, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 2),
                  Text(
                    [
                      profile.course,
                      profile.institution,
                    ].where((e) => e != null && e.isNotEmpty).join(' · '),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            StatusPill(
              label: profile.isActive ? 'Ativo' : 'Inativo',
              tone: profile.isActive
                  ? StatusPillTone.positive
                  : StatusPillTone.neutral,
            ),
          ],
        ),
        const SizedBox(height: 16),
        ProfileInfoRows(profile: profile),
        SwitchListTile(
          key: const Key('profile_active_switch'),
          contentPadding: EdgeInsets.zero,
          value: profile.isActive,
          onChanged: busy || cannotDeactivate ? null : onToggle,
          title: const Text('Conta ativa'),
          subtitle: Text(
            cannotDeactivate
                ? 'Remova o acesso de administrador antes de desativar.'
                : 'A mudança fica registrada com seu nome e a hora.',
          ),
        ),
        if (!ehAPropriaConta)
          ListTile(
            key: const Key('profile_role_action'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.shield_outlined),
            title: Text(
              profile.role == 'ADMIN'
                  ? 'Remover acesso de administrador'
                  : 'Tornar administrador',
            ),
            subtitle: const Text('Fica registrado com seu nome e a hora.'),
            enabled:
                !busy &&
                (profile.role == 'ADMIN' || profile.isActive) &&
                !ehUltimoAdmin,
            onTap: busy ? null : onToggleRole,
          ),
        if (onRemoveFromRoute != null)
          ListTile(
            key: const Key('profile_remove_from_route'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(
              Icons.person_remove_outlined,
              color: AppColors.danger,
            ),
            title: const Text(
              'Remover da rota',
              style: TextStyle(color: AppColors.danger),
            ),
            subtitle: const Text(
              'Para voltar, precisa de um código de acesso válido.',
            ),
            enabled: !busy,
            onTap: busy ? null : onRemoveFromRoute,
          ),
        const Divider(),
        Text('Idas recentes', style: theme.textTheme.titleSmall),
        const SizedBox(height: 6),
        Text(
          profile.recentAttendance.isEmpty
              ? 'Nenhuma nos últimos 6 meses.'
              : profile.recentAttendance.take(6).map(formatDate).join(' · '),
          style: theme.textTheme.bodyMedium,
        ),
        if (profile.statusHistory.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Histórico de status', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final c in profile.statusHistory)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${c.activated ? 'Ativado' : 'Desativado'}'
                '${c.adminName == null ? '' : ' por ${c.adminName}'}'
                ' · ${formatDateTime(c.at)}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.textSecondary,
                ),
              ),
            ),
        ],
      ],
    );
  }
}

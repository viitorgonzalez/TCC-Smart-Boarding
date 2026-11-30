import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/text/plural.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/app_card.dart';
import '../../../core/widgets/institution_breakdown.dart';
import '../../../core/widgets/status_pill.dart';
import '../../trip/providers/trip_provider.dart';
import '../../trip/screens/trip_screen.dart';
import '../../trip/services/trip_service.dart';
import '../models/daily_list_model.dart';
import '../screens/admin_list_entries_screen.dart';

/// Card da lista de hoje no detalhe da rota (admin, seção 5.1.7): data,
/// contagem, situação, divisão por instituição e as ações do dia.
class DailyListCard extends StatelessWidget {
  final DailyList list;
  final VoidCallback onToggleStatus;
  final VoidCallback onDelete;

  /// Chamado ao voltar de "Ver inscritos" (o admin pode ter incluído alguém).
  final VoidCallback onEntriesClosed;

  const DailyListCard({
    super.key,
    required this.list,
    required this.onToggleStatus,
    required this.onDelete,
    required this.onEntriesClosed,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      formatDate(list.date),
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      contagem(
                        list.totalEntries,
                        'inscrito',
                        'inscritos',
                        zero: 'Ninguém inscrito',
                      ),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              StatusPill(
                label: list.isOpen ? 'Aberta' : 'Fechada',
                tone: list.isOpen
                    ? StatusPillTone.positive
                    : StatusPillTone.neutral,
              ),
            ],
          ),
          if (list.entriesByInstitution.isNotEmpty) ...[
            const SizedBox(height: 16),
            InstitutionBreakdown(
              counts: {
                for (final e in list.entriesByInstitution) e.name: e.count,
              },
            ),
          ],
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChangeNotifierProvider(
                  create: (_) => TripProvider(TripService(), list.id)..load(),
                  child: const TripScreen(),
                ),
              ),
            ),
            icon: const Icon(Icons.directions_bus_outlined, size: 18),
            label: const Text('Conduzir trajeto'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => AdminListEntriesScreen(list: list),
              ),
            ).then((_) => onEntriesClosed()),
            icon: const Icon(Icons.people_alt_outlined, size: 18),
            label: const Text('Ver inscritos'),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onToggleStatus,
                  icon: Icon(
                    list.isOpen ? Icons.lock_outline : Icons.lock_open_outlined,
                    size: 18,
                  ),
                  label: Text(list.isOpen ? 'Fechar agora' : 'Reabrir'),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.outlined(
                onPressed: onDelete,
                tooltip: 'Apagar lista',
                icon: const Icon(Icons.delete_outline),
                style: IconButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: const BorderSide(color: AppColors.stroke),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../../../core/models/trip_type.dart';
import '../../../core/widgets/initials_avatar.dart';
import '../../../core/widgets/trip_type_chip.dart';
import '../models/student_report_model.dart';

/// Seções de exibição de relatório, comuns às telas do admin e do aluno.
/// O que cada tela mostra é decidido nela (o admin vê o e-mail; o aluno vê
/// os veículos propostos), não escondido aqui.

class ReportInfoRow extends StatelessWidget {
  final String label;
  final String value;
  const ReportInfoRow(this.label, this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Text(
            '$label: ',
            style: TextStyle(
              color: Colors.grey.shade600,
              fontWeight: FontWeight.w500,
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }
}

class ReportSectionTitle extends StatelessWidget {
  final String text;
  const ReportSectionTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 8),
      child: Text(
        text,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
      ),
    );
  }
}

/// Um chip por direção, com a contagem (`ROUND_TRIP`/`TO_CAMPUS`/`FROM_CAMPUS`).
class DirectionChips extends StatelessWidget {
  final Map<String, int> counts;
  const DirectionChips({super.key, required this.counts});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in tripTypes)
          Chip(
            avatar: Icon(t.icon, size: 18),
            label: Text('${t.label}: ${counts[t.value] ?? 0}'),
          ),
      ],
    );
  }
}

class PassengerTile extends StatelessWidget {
  final int position;
  final String fullName;
  final String? tripType;
  final bool addedByAdmin;
  final String? subtitle;

  const PassengerTile({
    super.key,
    required this.position,
    required this.fullName,
    this.tripType,
    this.addedByAdmin = false,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: InitialsAvatar(text: '$position'),
      title: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: Text(fullName)),
          if (addedByAdmin) ...[
            const SizedBox(width: 6),
            const Tooltip(
              message: 'Incluído pelo admin',
              child: Icon(Icons.admin_panel_settings_outlined, size: 16),
            ),
          ],
        ],
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: tripType != null ? TripTypeChip(tripType: tripType) : null,
    );
  }
}

class ProposedVehiclesCard extends StatelessWidget {
  final List<ProposedVehicle> vehicles;
  final int shortfall;
  const ProposedVehiclesCard({
    super.key,
    required this.vehicles,
    required this.shortfall,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(
        children: [
          if (vehicles.isEmpty)
            const ListTile(title: Text('Nenhum veículo proposto.')),
          for (final v in vehicles)
            ListTile(
              leading: const Icon(Icons.directions_bus_outlined),
              title: Text(v.label),
              trailing: Text('${v.capacity} lugares'),
            ),
          if (shortfall > 0)
            ListTile(
              leading: const Icon(Icons.warning_amber_outlined),
              title: Text('Faltam $shortfall lugares na frota da rota.'),
            ),
        ],
      ),
    );
  }
}

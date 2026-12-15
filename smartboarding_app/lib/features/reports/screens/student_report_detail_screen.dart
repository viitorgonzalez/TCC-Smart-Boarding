import 'package:flutter/material.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/async_value.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/async_builder.dart';
import '../models/student_report_model.dart';
import '../services/report_service.dart';
import '../widgets/report_sections.dart';

/// Detalhe do relatório para o aluno (seção 5.1.10), no mesmo layout do
/// detalhe do admin (Figura 5.10b): totais, veículo proposto (RF08, seção
/// 4.7.2), por direção e lista de inscritos (nome, direção, "Incluído pelo
/// admin").
/// O backend já não manda e-mail; nada é escondido aqui.
class StudentReportDetailScreen extends StatefulWidget {
  final String reportId;
  const StudentReportDetailScreen({super.key, required this.reportId});

  @override
  State<StudentReportDetailScreen> createState() =>
      _StudentReportDetailScreenState();
}

class _StudentReportDetailScreenState extends State<StudentReportDetailScreen> {
  final _service = ReportService();
  AsyncValue<StudentReportDetail> _state = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _state = const AsyncLoading());
    try {
      final report = await _service.getMyReport(widget.reportId);
      if (mounted) setState(() => _state = AsyncData(report));
    } catch (e) {
      if (mounted) {
        setState(() => _state = AsyncError(AppException.fromError(e)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (_state) {
          AsyncData(:final value) => value.routeName,
          _ => 'Relatório',
        }),
      ),
      body: AsyncBuilder(
        value: _state,
        onRetry: _load,
        builder: (report) => _Body(report: report),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final StudentReportDetail report;
  const _Body({required this.report});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  report.routeName,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
                const Divider(height: 24),
                ReportInfoRow('Data', formatDate(report.listDate)),
                ReportInfoRow('Total de inscritos', '${report.totalEntries}'),
                ReportInfoRow(
                  'Total de ida',
                  '${report.roundTrip + report.toCampus}',
                ),
                ReportInfoRow(
                  'Total de volta',
                  '${report.roundTrip + report.fromCampus}',
                ),
                ReportInfoRow(
                  report.vehicles.length > 1
                      ? 'Veículos propostos'
                      : 'Veículo proposto',
                  report.vehicles.isEmpty
                      ? 'nenhum'
                      : report.vehicles
                            .map((v) => '${v.label} · ${v.capacity} lugares')
                            .join('  +  '),
                ),
                if (report.capacityShortfall > 0)
                  ReportInfoRow(
                    'Passageiros sem lugar',
                    '${report.capacityShortfall}',
                  ),
              ],
            ),
          ),
        ),
        const ReportSectionTitle('Por direção'),
        DirectionChips(
          counts: {
            'ROUND_TRIP': report.roundTrip,
            'TO_CAMPUS': report.toCampus,
            'FROM_CAMPUS': report.fromCampus,
          },
        ),
        const ReportSectionTitle('Lista de inscritos'),
        if (report.passengers.isEmpty)
          Text(
            'Ninguém na lista.',
            style: TextStyle(color: Colors.grey.shade500),
          )
        else
          for (final (i, p) in report.passengers.indexed)
            PassengerTile(
              position: i + 1,
              fullName: p.fullName,
              tripType: p.tripType,
              addedByAdmin: p.addedByAdmin,
            ),
      ],
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/utils/async_value.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/async_builder.dart';
import '../../../core/models/trip_type.dart';
import '../models/report_model.dart';
import '../services/report_service.dart';
import '../widgets/report_sections.dart';

class ReportDetailScreen extends StatelessWidget {
  final String reportId;
  const ReportDetailScreen({super.key, required this.reportId});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => _DetailProvider(ReportService(), reportId)..load(),
      child: const _DetailView(),
    );
  }
}

class _DetailProvider extends ChangeNotifier {
  final ReportService _service;
  final String reportId;

  AsyncValue<ReportDetail> _state = const AsyncLoading();
  AsyncValue<ReportDetail> get state => _state;

  _DetailProvider(this._service, this.reportId);

  Future<void> load() async {
    _state = const AsyncLoading();
    notifyListeners();
    try {
      _state = AsyncData(await _service.getById(reportId));
    } catch (e) {
      _state = AsyncError(AppException.fromError(e));
    }
    notifyListeners();
  }
}

class _DetailView extends StatelessWidget {
  const _DetailView();

  @override
  Widget build(BuildContext context) {
    return Consumer<_DetailProvider>(
      builder: (context, provider, _) => Scaffold(
        appBar: AppBar(
          title: Text(switch (provider.state) {
            AsyncData(:final value) => value.routeName,
            _ => 'Relatório',
          }),
        ),
        body: AsyncBuilder(
          value: provider.state,
          onRetry: provider.load,
          builder: (report) => _ReportBody(report: report),
        ),
      ),
    );
  }
}

class _ReportBody extends StatelessWidget {
  final ReportDetail report;
  const _ReportBody({required this.report});

  @override
  Widget build(BuildContext context) {
    List<dynamic> enrolled = [];
    if (report.snapshotData != null) {
      try {
        enrolled = jsonDecode(report.snapshotData!) as List;
      } catch (_) {}
    }

    final counts = <String, int>{for (final t in tripTypes) t.value: 0};
    for (final e in enrolled) {
      final tt = (e as Map)['tripType']?.toString();
      if (tt != null && counts.containsKey(tt)) counts[tt] = counts[tt]! + 1;
    }
    final hasDirections = counts.values.any((v) => v > 0);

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
                if (hasDirections)
                  ReportInfoRow(
                    'Total de ida',
                    '${counts['ROUND_TRIP']! + counts['TO_CAMPUS']!}',
                  ),
                if (hasDirections)
                  ReportInfoRow(
                    'Total de volta',
                    '${counts['ROUND_TRIP']! + counts['FROM_CAMPUS']!}',
                  ),
                ReportInfoRow('Gerado em', formatDateTime(report.generatedAt)),
              ],
            ),
          ),
        ),
        if (hasDirections) ...[
          const ReportSectionTitle('Por direção'),
          DirectionChips(counts: counts),
        ],
        const ReportSectionTitle('Lista de inscritos'),
        if (enrolled.isEmpty)
          Text(
            'Sem dados de inscritos.',
            style: TextStyle(color: Colors.grey.shade500),
          )
        else
          ...enrolled.asMap().entries.map((e) {
            final data = e.value as Map<String, dynamic>;
            return PassengerTile(
              position: e.key + 1,
              fullName: data['fullName']?.toString() ?? '',
              tripType: data['tripType']?.toString(),
              addedByAdmin: data['addedByAdmin']?.toString() == 'true',
              subtitle: data['email']?.toString() ?? '',
            );
          }),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/text/plural.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/app_list_group.dart';
import '../../../core/utils/async_value.dart';
import '../../../core/utils/date_format.dart';
import '../../../core/widgets/async_builder.dart';
import '../../../core/widgets/empty_state.dart';
import '../models/student_report_model.dart';
import '../services/report_service.dart';
import 'student_report_detail_screen.dart';

/// Relatórios do aluno (RF16): últimos 7 dias das rotas de que ele é membro.
class StudentReportsScreen extends StatefulWidget {
  const StudentReportsScreen({super.key});

  @override
  State<StudentReportsScreen> createState() => _StudentReportsScreenState();
}

class _StudentReportsScreenState extends State<StudentReportsScreen> {
  final _service = ReportService();
  AsyncValue<List<StudentReportSummary>> _state = const AsyncLoading();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _state = const AsyncLoading());
    try {
      final reports = await _service.getMyReports();
      if (mounted) setState(() => _state = AsyncData(reports));
    } catch (e) {
      if (mounted) {
        setState(() => _state = AsyncError(AppException.fromError(e)));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Relatórios')),
      body: AsyncBuilder(
        value: _state,
        onRetry: _load,
        builder: (reports) {
          if (reports.isEmpty) {
            return const EmptyState(
              icon: Icons.assessment_outlined,
              title: 'Nenhum relatório nos últimos 7 dias',
              subtitle: 'Os relatórios aparecem aqui quando a lista fecha.',
            );
          }
          return RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                AppListGroup(
                  dividerIndent: 68,
                  children: [
                    for (final report in reports) _ReportTile(report: report),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ReportTile extends StatelessWidget {
  final StudentReportSummary report;
  const _ReportTile({required this.report});

  @override
  Widget build(BuildContext context) {
    return AppListItem(
      leading: const Icon(Icons.bar_chart_outlined, color: AppColors.deepTeal),
      title: report.routeName,
      subtitle:
          '${formatDate(report.listDate)} · '
          '${contagem(report.totalEntries, 'inscrito', 'inscritos')}',
      trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => StudentReportDetailScreen(reportId: report.id),
        ),
      ),
    );
  }
}

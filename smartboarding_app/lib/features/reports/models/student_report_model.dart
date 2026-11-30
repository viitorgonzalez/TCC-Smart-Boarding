/// Relatório visto pelo aluno (`/api/me/reports`, RF16): últimos 7 dias das
/// rotas dele. O DTO não traz e-mail nem id de ninguém.
class StudentReportSummary {
  final String id;
  final String listDate;
  final String routeName;
  final int totalEntries;

  const StudentReportSummary({
    required this.id,
    required this.listDate,
    required this.routeName,
    required this.totalEntries,
  });

  factory StudentReportSummary.fromJson(Map<String, dynamic> json) =>
      StudentReportSummary(
        id: json['id'] as String,
        listDate: json['listDate'] as String? ?? '',
        routeName: json['routeName'] as String? ?? '',
        totalEntries: json['totalEntries'] as int? ?? 0,
      );
}

class StudentReportPassenger {
  final String fullName;
  final String? tripType;
  final bool addedByAdmin;

  const StudentReportPassenger({
    required this.fullName,
    this.tripType,
    this.addedByAdmin = false,
  });

  factory StudentReportPassenger.fromJson(Map<String, dynamic> json) =>
      StudentReportPassenger(
        fullName: json['fullName'] as String? ?? '',
        tripType: json['tripType'] as String?,
        addedByAdmin: json['addedByAdmin'] as bool? ?? false,
      );
}

class ProposedVehicle {
  final String label;
  final int capacity;

  const ProposedVehicle({required this.label, required this.capacity});

  factory ProposedVehicle.fromJson(Map<String, dynamic> json) =>
      ProposedVehicle(
        label: json['label'] as String? ?? '',
        capacity: json['capacity'] as int? ?? 0,
      );
}

class StudentReportDetail extends StudentReportSummary {
  final int roundTrip;
  final int toCampus;
  final int fromCampus;
  final List<StudentReportPassenger> passengers;
  final List<ProposedVehicle> vehicles;
  final int capacityShortfall;

  const StudentReportDetail({
    required super.id,
    required super.listDate,
    required super.routeName,
    required super.totalEntries,
    required this.roundTrip,
    required this.toCampus,
    required this.fromCampus,
    required this.passengers,
    required this.vehicles,
    required this.capacityShortfall,
  });

  factory StudentReportDetail.fromJson(Map<String, dynamic> json) {
    final summary = StudentReportSummary.fromJson(json);
    List<T> list<T>(String key, T Function(Map<String, dynamic>) from) =>
        (json[key] as List? ?? const [])
            .map((e) => from(e as Map<String, dynamic>))
            .toList();
    return StudentReportDetail(
      id: summary.id,
      listDate: summary.listDate,
      routeName: summary.routeName,
      totalEntries: summary.totalEntries,
      roundTrip: json['roundTrip'] as int? ?? 0,
      toCampus: json['toCampus'] as int? ?? 0,
      fromCampus: json['fromCampus'] as int? ?? 0,
      passengers: list('passengers', StudentReportPassenger.fromJson),
      vehicles: list('proposedVehicles', ProposedVehicle.fromJson),
      capacityShortfall: json['capacityShortfall'] as int? ?? 0,
    );
  }
}

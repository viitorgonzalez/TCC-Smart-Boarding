import '../../../core/utils/app_clock.dart';
import '../../../core/utils/date_format.dart';

class DailyList {
  final String id;
  final String routeId;
  final String routeName;
  final String date;
  final String status;
  final int totalEntries;

  final bool enrolled;
  final String? tripType;

  final String? closeTime;

  final List<InstitutionCount> entriesByInstitution;

  final List<VehicleSummary> vehicles;

  final List<VehicleSummary> proposedVehicles;

  final int capacityShortfall;

  final List<StopPoint> stops;

  final bool tripInProgress;

  final MyTripTime? myTripTime;

  /// Se a API diz que a lista aceita entrada agora (`acceptingEntries`, a
  /// mesma regra que recusa a inscrição). Ausente na resposta, vale `false`.
  final bool acceptingEntries;

  /// Hora de Brasília em que a resposta chegou. Distingue a lista aberta
  /// pelo admin fora do horário (já vencida ao chegar) da lista normal que
  /// vence com a tela aberta.
  final DateTime? fetchedAt;

  const DailyList({
    required this.id,
    required this.routeId,
    required this.routeName,
    required this.date,
    required this.status,
    required this.totalEntries,
    this.tripInProgress = false,
    this.myTripTime,
    this.enrolled = false,
    this.tripType,
    this.closeTime,
    this.entriesByInstitution = const [],
    this.vehicles = const [],
    this.proposedVehicles = const [],
    this.capacityShortfall = 0,
    this.stops = const [],
    this.acceptingEntries = false,
    this.fetchedAt,
  });

  factory DailyList.fromJson(Map<String, dynamic> json) {
    return DailyList(
      id: json['id'] as String,
      routeId: json['routeId'] as String,
      routeName: json['routeName'] as String,
      date: json['date'] as String,
      status: json['status'] as String,
      totalEntries: json['totalEntries'] as int,
      enrolled: json['enrolled'] as bool? ?? false,
      tripType: json['tripType'] as String?,
      closeTime: json['closeTime'] as String?,
      entriesByInstitution: (json['entriesByInstitution'] as List? ?? const [])
          .map((e) => InstitutionCount.fromJson(e as Map<String, dynamic>))
          .toList(),
      vehicles: (json['vehicles'] as List? ?? const [])
          .map((e) => VehicleSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      proposedVehicles: (json['proposedVehicles'] as List? ?? const [])
          .map((e) => VehicleSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      capacityShortfall: json['capacityShortfall'] as int? ?? 0,
      stops: (json['stops'] as List? ?? const [])
          .map((e) => StopPoint.fromJson(e as Map<String, dynamic>))
          .toList(),
      tripInProgress: json['tripInProgress'] as bool? ?? false,
      myTripTime: json['myTripTime'] == null
          ? null
          : MyTripTime.fromJson(json['myTripTime'] as Map<String, dynamic>),
      acceptingEntries: json['acceptingEntries'] as bool? ?? false,
      fetchedAt: brazilTimeFromUtc(relogioDoApp.now()),
    );
  }

  bool get isOpen => status == 'OPEN';

  /// Aberta pelo admin fora do horário (reaberta ou criada depois do
  /// fechamento, monografia 4.7.1): a API aceitava mesmo com o horário já
  /// vencido quando a resposta chegou. Vale até o fim do dia.
  bool get openedOutsideHours =>
      acceptingEntries &&
      fetchedAt != null &&
      parseTimeOfDay(closeTime) != null &&
      timeUntilListClose(closeTime, fetchedAt) == null;

  /// Quem decide é a API. O app só encerra sozinho, ao vivo, a lista normal
  /// cujo horário passa com a tela aberta; nunca reabre o que a API fechou.
  bool get acceptsChanges {
    if (!isOpen || !acceptingEntries) return false;
    if (openedOutsideHours || parseTimeOfDay(closeTime) == null) return true;
    return timeUntilListClose(closeTime) != null;
  }
}

class InstitutionCount {
  final String name;
  final int count;

  const InstitutionCount({required this.name, required this.count});

  factory InstitutionCount.fromJson(Map<String, dynamic> json) =>
      InstitutionCount(
        name: json['name'] as String,
        count: json['count'] as int,
      );
}

class VehicleSummary {
  final String label;
  final int capacity;

  const VehicleSummary({required this.label, required this.capacity});

  factory VehicleSummary.fromJson(Map<String, dynamic> json) => VehicleSummary(
    label: json['label'] as String,
    capacity: json['capacity'] as int,
  );
}

class StopPoint {
  final String name;
  final double? latitude;
  final double? longitude;
  final int sequence;

  const StopPoint({
    required this.name,
    required this.sequence,
    this.latitude,
    this.longitude,
  });

  bool get hasCoordinates => latitude != null && longitude != null;

  factory StopPoint.fromJson(Map<String, dynamic> json) => StopPoint(
    name: json['name'] as String,
    sequence: json['sequence'] as int,
    latitude: (json['latitude'] as num?)?.toDouble(),
    longitude: (json['longitude'] as num?)?.toDouble(),
  );
}

class MyTripTime {
  final String stopName;
  final int avgMinutes;

  final bool fallback;

  const MyTripTime({
    required this.stopName,
    required this.avgMinutes,
    this.fallback = false,
  });

  factory MyTripTime.fromJson(Map<String, dynamic> json) => MyTripTime(
    stopName: json['stopName'] as String,
    avgMinutes: json['avgMinutes'] as int,
    fallback: json['fallback'] as bool? ?? false,
  );
}

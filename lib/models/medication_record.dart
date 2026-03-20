class MedicationRecord {
  final String id;
  final String patientId;
  final String? visitId;
  final String? practiceLocationId;
  final String medicationName;
  final String dosage;
  final String frequency;
  final String? route;
  final int? quantity;
  final int? durationDays;
  final String? instructions;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  MedicationRecord({
    required this.id,
    required this.patientId,
    required this.medicationName,
    required this.dosage,
    required this.frequency,
    required this.status,
    this.visitId,
    this.practiceLocationId,
    this.route,
    this.quantity,
    this.durationDays,
    this.instructions,
    this.startDate,
    this.endDate,
    this.createdAt,
    this.updatedAt,
  });

  factory MedicationRecord.fromJson(Map<String, dynamic> json) {
    return MedicationRecord(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      visitId: json['visit_id'] as String?,
      practiceLocationId: json['practice_location_id'] as String?,
      medicationName: (json['medication_name'] as String?)?.trim() ?? '',
      dosage: (json['dosage'] as String?)?.trim() ?? '',
      frequency: (json['frequency'] as String?)?.trim() ?? '',
      route: (json['route'] as String?)?.trim(),
      quantity: json['quantity'] as int?,
      durationDays: json['duration_days'] as int?,
      instructions: (json['instructions'] as String?)?.trim(),
      status: (json['status'] as String?)?.trim() ?? 'active',
      startDate: _tryParseDate(json['start_date']),
      endDate: _tryParseDate(json['end_date']),
      createdAt: _tryParseDateTime(json['created_at']),
      updatedAt: _tryParseDateTime(json['updated_at']),
    );
  }

  static DateTime? _tryParseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static DateTime? _tryParseDateTime(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }
}

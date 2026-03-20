class ProblemItem {
  final String id;
  final String patientId;
  final String diagnosisName;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? notes;
  final DateTime? createdAt;

  ProblemItem({
    required this.id,
    required this.patientId,
    required this.diagnosisName,
    required this.status,
    this.startDate,
    this.endDate,
    this.notes,
    this.createdAt,
  });

  factory ProblemItem.fromJson(Map<String, dynamic> json) {
    return ProblemItem(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      diagnosisName: (json['diagnosis_name'] as String?)?.trim() ?? '',
      status: (json['status'] as String?)?.trim() ?? 'active',
      startDate: _tryParseDate(json['start_date']),
      endDate: _tryParseDate(json['end_date']),
      notes: (json['notes'] as String?)?.trim(),
      createdAt: _tryParseDateTime(json['created_at']),
    );
  }

  Map<String, dynamic> toUpdateJson() {
    return {
      'diagnosis_name': diagnosisName,
      'status': status,
      'start_date': _toDateString(startDate),
      'end_date': _toDateString(endDate),
      'notes': _nullIfBlank(notes),
    };
  }

  static DateTime? _tryParseDate(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static DateTime? _tryParseDateTime(dynamic value) {
    if (value is! String || value.trim().isEmpty) return null;
    return DateTime.tryParse(value);
  }

  static String? _toDateString(DateTime? date) {
    if (date == null) return null;
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

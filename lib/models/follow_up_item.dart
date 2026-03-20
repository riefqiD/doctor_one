class FollowUpItem {
  final String id;
  final String patientId;
  final String patientName;
  final String? patientNik;
  final DateTime targetDate;
  final String status;
  final String? reason;

  FollowUpItem({
    required this.id,
    required this.patientId,
    required this.patientName,
    required this.targetDate,
    required this.status,
    this.patientNik,
    this.reason,
  });

  factory FollowUpItem.fromJson(Map<String, dynamic> json) {
    final patientData = _parsePatientData(json['patients']);
    return FollowUpItem(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      patientName: (patientData['full_name'] as String?)?.trim() ?? 'Unknown',
      patientNik: patientData['nik'] as String?,
      targetDate: DateTime.parse(json['target_date'] as String),
      status: (json['status'] as String?)?.trim() ?? 'pending',
      reason: json['reason'] as String?,
    );
  }

  static Map<String, dynamic> _parsePatientData(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>) {
      return raw.first as Map<String, dynamic>;
    }
    return {};
  }
}

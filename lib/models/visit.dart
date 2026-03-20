class Visit {
  final String id;
  final String patientId;
  final String practiceLocationId;
  final DateTime visitDate;
  final String? visitType;
  final String chiefComplaint;
  final String? historyIllness;
  final String? physicalExam;
  final String? primaryDiagnosis;
  final String? secondaryDiagnoses;
  final String? procedureAction;
  final String? doctorNotes;
  final String status;
  final DateTime? createdAt;
  final String? practiceLocationName;
  final String? practiceLocationType;

  Visit({
    required this.id,
    required this.patientId,
    required this.practiceLocationId,
    required this.visitDate,
    required this.chiefComplaint,
    required this.status,
    this.visitType,
    this.historyIllness,
    this.physicalExam,
    this.primaryDiagnosis,
    this.secondaryDiagnoses,
    this.procedureAction,
    this.doctorNotes,
    this.createdAt,
    this.practiceLocationName,
    this.practiceLocationType,
  });

  factory Visit.fromJson(Map<String, dynamic> json) {
    final locationData = _parseLocationData(json['practice_locations']);
    return Visit(
      id: json['id'] as String,
      patientId: json['patient_id'] as String,
      practiceLocationId: json['practice_location_id'] as String,
      visitDate: DateTime.parse(json['visit_date'] as String),
      visitType: json['visit_type'] as String?,
      chiefComplaint: (json['chief_complaint'] as String?)?.trim() ?? '',
      historyIllness: json['history_illness'] as String?,
      physicalExam: json['physical_exam'] as String?,
      primaryDiagnosis: json['primary_diagnosis'] as String?,
      secondaryDiagnoses: json['secondary_diagnoses'] as String?,
      procedureAction: json['procedure_action'] as String?,
      doctorNotes: json['doctor_notes'] as String?,
      status: (json['status'] as String?)?.trim() ?? 'draft',
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'] as String),
      practiceLocationName: locationData['name'] as String?,
      practiceLocationType: locationData['type'] as String?,
    );
  }

  static Map<String, dynamic> _parseLocationData(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is List && raw.isNotEmpty && raw.first is Map<String, dynamic>) {
      return raw.first as Map<String, dynamic>;
    }
    return {};
  }
}

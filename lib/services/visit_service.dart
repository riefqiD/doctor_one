import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/medication_input.dart';
import '../models/visit.dart';
import 'doctor_service.dart';

class VisitService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  Future<List<Visit>> getPatientVisits(String patientId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      final response = await _supabase
          .from('visits')
          .select('''
            id,
            patient_id,
            practice_location_id,
            visit_date,
            visit_type,
            chief_complaint,
            history_illness,
            physical_exam,
            primary_diagnosis,
            secondary_diagnoses,
            procedure_action,
            doctor_notes,
            status,
            created_at,
            practice_locations(name, type)
          ''')
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .order('visit_date', ascending: false);

      final data = response as List<dynamic>;
      return data
          .map((json) => Visit.fromJson(json as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load visits: ${error.message}');
    }
  }

  Future<Visit> addVisit({
    required String patientId,
    required String practiceLocationId,
    required String chiefComplaint,
    String? visitType,
    String? historyIllness,
    String? physicalExam,
    String? primaryDiagnosis,
    String? secondaryDiagnoses,
    String? procedureAction,
    String? doctorNotes,
    String status = 'final',
    DateTime? visitDate,
    List<MedicationInput> medications = const [],
    DateTime? followUpDate,
    String? followUpReason,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final normalizedVisitType = _nullIfBlank(visitType);
    final resolvedHistoryIllness = await _resolveHistoryIllness(
      patientId: patientId,
      visitType: normalizedVisitType,
      providedHistoryIllness: historyIllness,
    );

    try {
      final response = await _supabase
          .from('visits')
          .insert({
            'doctor_id': doctorId,
            'patient_id': patientId,
            'practice_location_id': practiceLocationId,
            'visit_date': (visitDate ?? DateTime.now())
                .toUtc()
                .toIso8601String(),
            'visit_type': normalizedVisitType,
            'chief_complaint': chiefComplaint.trim(),
            'history_illness': resolvedHistoryIllness,
            'physical_exam': _nullIfBlank(physicalExam),
            'primary_diagnosis': _nullIfBlank(primaryDiagnosis),
            'secondary_diagnoses': _nullIfBlank(secondaryDiagnoses),
            'procedure_action': _nullIfBlank(procedureAction),
            'doctor_notes': _nullIfBlank(doctorNotes),
            'status': status,
          })
          .select()
          .single();

      final visit = Visit.fromJson(response);

      if (medications.isNotEmpty) {
        await _insertMedications(
          doctorId: doctorId,
          patientId: patientId,
          visitId: visit.id,
          practiceLocationId: practiceLocationId,
          medications: medications,
          startDate: visitDate ?? DateTime.now(),
        );
      }

      if (followUpDate != null) {
        await _insertFollowUp(
          doctorId: doctorId,
          patientId: patientId,
          visitId: visit.id,
          targetDate: followUpDate,
          reason: followUpReason,
        );
      }

      return visit;
    } on PostgrestException catch (error) {
      throw Exception('Failed to save visit: ${error.message}');
    }
  }

  Future<String?> getLatestHistoryIllness(String patientId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('visits')
          .select('history_illness')
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .not('history_illness', 'is', null)
          .order('visit_date', ascending: false)
          .limit(1)
          .maybeSingle();

      if (response == null) return null;
      return _nullIfBlank(response['history_illness'] as String?);
    } on PostgrestException catch (error) {
      throw Exception(
        'Failed to load previous history of present illness: ${error.message}',
      );
    }
  }

  Future<List<String>> getActiveMedicationSummaries(
    String patientId, {
    int limit = 5,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('medications')
          .select('medication_name, dosage, frequency')
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(limit);

      final data = response as List<dynamic>;
      return data.map((item) {
        final row = item as Map<String, dynamic>;
        final name = (row['medication_name'] as String?)?.trim() ?? '-';
        final dosage = (row['dosage'] as String?)?.trim() ?? '';
        final frequency = (row['frequency'] as String?)?.trim() ?? '';
        return [
          name,
          dosage,
          frequency,
        ].where((text) => text.isNotEmpty).join(' | ');
      }).toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load active medications: ${error.message}');
    }
  }

  Future<List<String>> getActiveProblems(
    String patientId, {
    int limit = 5,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('problems')
          .select('diagnosis_name')
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .eq('status', 'active')
          .order('created_at', ascending: false)
          .limit(limit);

      final data = response as List<dynamic>;
      return data.map((item) {
        final row = item as Map<String, dynamic>;
        return (row['diagnosis_name'] as String?)?.trim() ?? '-';
      }).toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load active problems: ${error.message}');
    }
  }

  Future<DateTime?> getNextPendingFollowUpDate(String patientId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('follow_ups')
          .select('target_date')
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .eq('status', 'pending')
          .order('target_date', ascending: true)
          .limit(1)
          .maybeSingle();

      if (response == null || response['target_date'] == null) {
        return null;
      }
      return DateTime.parse(response['target_date'] as String);
    } on PostgrestException catch (error) {
      throw Exception('Failed to load follow-up date: ${error.message}');
    }
  }

  String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  Future<String?> _resolveHistoryIllness({
    required String patientId,
    required String? visitType,
    required String? providedHistoryIllness,
  }) async {
    final manualHistory = _nullIfBlank(providedHistoryIllness);
    if (visitType == 'new') return manualHistory;
    if (!_isFollowUpVisitType(visitType)) return manualHistory;
    if (manualHistory != null) return manualHistory;
    return getLatestHistoryIllness(patientId);
  }

  bool _isFollowUpVisitType(String? visitType) {
    return visitType == 'control' || visitType == 'teleconsultation';
  }

  Future<void> _insertMedications({
    required String doctorId,
    required String patientId,
    required String visitId,
    required String practiceLocationId,
    required List<MedicationInput> medications,
    required DateTime startDate,
  }) async {
    final startDateValue = _toDateString(startDate);
    final payload = medications
        .map(
          (item) => {
            'doctor_id': doctorId,
            'patient_id': patientId,
            'visit_id': visitId,
            'practice_location_id': practiceLocationId,
            'medication_name': item.medicationName.trim(),
            'dosage': item.dosage.trim(),
            'frequency': item.frequency.trim(),
            'duration_days': item.durationDays,
            'instructions': _nullIfBlank(item.instructions),
            'status': 'active',
            'start_date': startDateValue,
          },
        )
        .toList();

    try {
      await _supabase.from('medications').insert(payload);
    } on PostgrestException catch (error) {
      throw Exception('Failed to save medications: ${error.message}');
    }
  }

  Future<void> _insertFollowUp({
    required String doctorId,
    required String patientId,
    required String visitId,
    required DateTime targetDate,
    String? reason,
  }) async {
    try {
      await _supabase.from('follow_ups').insert({
        'doctor_id': doctorId,
        'patient_id': patientId,
        'visit_id': visitId,
        'target_date': _toDateString(targetDate),
        'reason': _nullIfBlank(reason),
        'status': 'pending',
      });
    } on PostgrestException catch (error) {
      throw Exception('Failed to save follow-up: ${error.message}');
    }
  }

  String _toDateString(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}

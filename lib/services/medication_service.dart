import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/medication_record.dart';
import 'doctor_service.dart';

class MedicationService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  Future<List<MedicationRecord>> getActiveMedications(
    String patientId, {
    int limit = 50,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      final response = await _supabase
          .from('medications')
          .select()
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .eq('status', 'active')
          .order('start_date', ascending: false)
          .order('created_at', ascending: false)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => MedicationRecord.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load active medications: ${error.message}');
    }
  }

  Future<List<MedicationRecord>> getMedicationHistory(
    String patientId, {
    int limit = 100,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      final response = await _supabase
          .from('medications')
          .select()
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId)
          .neq('status', 'active')
          .order('end_date', ascending: false)
          .order('updated_at', ascending: false)
          .order('created_at', ascending: false)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => MedicationRecord.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load medication history: ${error.message}');
    }
  }

  Future<void> markCompleted(
    String medicationId, {
    DateTime? endDate,
  }) async {
    await _updateMedicationStatus(
      medicationId: medicationId,
      status: 'completed',
      endDate: endDate,
    );
  }

  Future<void> markStopped(
    String medicationId, {
    DateTime? endDate,
  }) async {
    await _updateMedicationStatus(
      medicationId: medicationId,
      status: 'stopped',
      endDate: endDate,
    );
  }

  Future<void> _updateMedicationStatus({
    required String medicationId,
    required String status,
    DateTime? endDate,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      await _supabase
          .from('medications')
          .update({
            'status': status,
            'end_date': _toDateString(endDate ?? DateTime.now()),
          })
          .eq('id', medicationId)
          .eq('doctor_id', doctorId)
          .eq('status', 'active');
    } on PostgrestException catch (error) {
      throw Exception('Failed to update medication status: ${error.message}');
    }
  }

  Future<void> changeRegimen({
    required String medicationId,
    required String dosage,
    required String frequency,
    String? medicationName,
    int? durationDays,
    String? instructions,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    Map<String, dynamic>? current;
    try {
      current = await _supabase
          .from('medications')
          .select()
          .eq('id', medicationId)
          .eq('doctor_id', doctorId)
          .maybeSingle();
    } on PostgrestException catch (error) {
      throw Exception('Failed to validate medication: ${error.message}');
    }

    if (current == null) {
      throw Exception('Medication record not found.');
    }

    final currentStatus = (current['status'] as String?)?.trim().toLowerCase();
    if (currentStatus != 'active') {
      throw Exception('Only active medications can be changed.');
    }

    final today = DateTime.now();
    final todayDate = _toDateString(today);

    try {
      await _supabase
          .from('medications')
          .update({'status': 'stopped', 'end_date': todayDate})
          .eq('id', medicationId)
          .eq('doctor_id', doctorId)
          .eq('status', 'active');
    } on PostgrestException catch (error) {
      throw Exception('Failed to close previous regimen: ${error.message}');
    }

    final nextMedicationName =
        _nullIfBlank(medicationName) ??
        ((current['medication_name'] as String?)?.trim() ?? '');
    final nextDosage = _nullIfBlank(dosage);
    final nextFrequency = _nullIfBlank(frequency);

    if (nextMedicationName.isEmpty || nextDosage == null || nextFrequency == null) {
      await _restorePreviousMedication(
        doctorId: doctorId,
        medicationId: medicationId,
      );
      throw Exception('Medication name, dosage, and frequency are required.');
    }

    final payload = {
      'doctor_id': doctorId,
      'patient_id': current['patient_id'],
      'visit_id': current['visit_id'],
      'practice_location_id': current['practice_location_id'],
      'medication_name': nextMedicationName,
      'dosage': nextDosage,
      'frequency': nextFrequency,
      'route': current['route'],
      'quantity': current['quantity'],
      'duration_days': durationDays ?? current['duration_days'],
      'instructions': _nullIfBlank(instructions) ?? current['instructions'],
      'status': 'active',
      'start_date': todayDate,
      'end_date': null,
    };

    try {
      await _supabase.from('medications').insert(payload);
    } on PostgrestException catch (error) {
      await _restorePreviousMedication(
        doctorId: doctorId,
        medicationId: medicationId,
      );
      throw Exception('Failed to create new regimen: ${error.message}');
    }
  }

  Future<void> _restorePreviousMedication({
    required String doctorId,
    required String medicationId,
  }) async {
    try {
      await _supabase
          .from('medications')
          .update({'status': 'active', 'end_date': null})
          .eq('id', medicationId)
          .eq('doctor_id', doctorId);
    } catch (_) {
      // Best-effort compensation to keep original active regimen.
    }
  }

  String _toDateString(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String? _nullIfBlank(String? value) {
    if (value == null) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }
}

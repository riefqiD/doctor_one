import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/problem_item.dart';
import 'doctor_service.dart';

class ProblemService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  Future<List<ProblemItem>> getProblems(
    String patientId, {
    String? status,
    int limit = 100,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      var query = _supabase
          .from('problems')
          .select()
          .eq('doctor_id', doctorId)
          .eq('patient_id', patientId);

      if (status != null && status != 'all') {
        query = query.eq('status', status);
      }

      final response = await query
          .order('created_at', ascending: false)
          .order('diagnosis_name', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => ProblemItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load problems: ${error.message}');
    }
  }

  Future<ProblemItem> addProblem({
    required String patientId,
    required String diagnosisName,
    String status = 'active',
    DateTime? startDate,
    DateTime? endDate,
    String? notes,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      final response = await _supabase
          .from('problems')
          .insert({
            'doctor_id': doctorId,
            'patient_id': patientId,
            'diagnosis_name': diagnosisName.trim(),
            'status': status,
            'start_date': _toDateString(startDate),
            'end_date': _toDateString(endDate),
            'notes': _nullIfBlank(notes),
          })
          .select()
          .single();

      return ProblemItem.fromJson(response);
    } on PostgrestException catch (error) {
      throw Exception('Failed to add problem: ${error.message}');
    }
  }

  Future<void> updateProblem(ProblemItem problem) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      await _supabase
          .from('problems')
          .update(problem.toUpdateJson())
          .eq('id', problem.id)
          .eq('doctor_id', doctorId);
    } on PostgrestException catch (error) {
      throw Exception('Failed to update problem: ${error.message}');
    }
  }

  Future<void> deleteProblem(String problemId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();

    try {
      await _supabase
          .from('problems')
          .delete()
          .eq('id', problemId)
          .eq('doctor_id', doctorId);
    } on PostgrestException catch (error) {
      throw Exception('Failed to delete problem: ${error.message}');
    }
  }

  Future<bool> addActiveProblemIfNotExists({
    required String patientId,
    required String diagnosisName,
    DateTime? startDate,
  }) async {
    final normalized = diagnosisName.trim().toLowerCase();
    if (normalized.isEmpty) {
      return false;
    }

    final activeProblems = await getProblems(patientId, status: 'active');
    final alreadyExists = activeProblems.any(
      (item) => item.diagnosisName.trim().toLowerCase() == normalized,
    );

    if (alreadyExists) {
      return false;
    }

    await addProblem(
      patientId: patientId,
      diagnosisName: diagnosisName,
      status: 'active',
      startDate: startDate ?? DateTime.now(),
    );
    return true;
  }

  String? _toDateString(DateTime? date) {
    if (date == null) return null;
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

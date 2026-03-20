import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/patient.dart';
import 'doctor_service.dart';

class PatientService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  /// Searches for patients matching a query (either by NIK or part of their name).
  Future<List<Patient>> searchPatients(
    String query, {
    int limit = 20,
    int offset = 0,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final cleanQuery = query.trim();
    try {
      final response = await _supabase
          .from('patients')
          .select()
          .eq('doctor_id', doctorId)
          .or(
            'nik.ilike.%$cleanQuery%,full_name.ilike.%$cleanQuery%,phone.ilike.%$cleanQuery%',
          )
          .order('full_name', ascending: true)
          .range(offset, offset + limit - 1);

      final List<dynamic> data = response;
      return data.map((json) => Patient.fromJson(json)).toList();
    } on PostgrestException catch (e) {
      throw Exception('Failed to search patients: ${e.message}');
    }
  }

  /// Fetches recently added patients for the main dashboard view.
  Future<List<Patient>> getRecentPatients() async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('patients')
          .select()
          .eq('doctor_id', doctorId)
          .order('created_at', ascending: false)
          .limit(10);

      final List<dynamic> data = response;
      return data.map((json) => Patient.fromJson(json)).toList();
    } on PostgrestException catch (e) {
      throw Exception('Failed to load recent patients: ${e.message}');
    }
  }

  Future<List<Patient>> getPatientsPage({
    int limit = 20,
    int offset = 0,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('patients')
          .select()
          .eq('doctor_id', doctorId)
          .order('full_name', ascending: true)
          .range(offset, offset + limit - 1);

      final List<dynamic> data = response;
      return data.map((json) => Patient.fromJson(json)).toList();
    } on PostgrestException catch (e) {
      throw Exception('Failed to load patient list: ${e.message}');
    }
  }

  Future<Patient?> getPatientById(String patientId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('patients')
          .select()
          .eq('doctor_id', doctorId)
          .eq('id', patientId)
          .maybeSingle();

      if (response == null) {
        return null;
      }
      return Patient.fromJson(response);
    } on PostgrestException catch (e) {
      throw Exception('Failed to load patient detail: ${e.message}');
    }
  }

  /// Adds a new patient to the database
  Future<Patient> addPatient(Patient patient) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final payload = patient.toJson()..['doctor_id'] = doctorId;
      final response = await _supabase
          .from('patients')
          .insert(payload)
          .select()
          .single();

      return Patient.fromJson(response);
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        throw Exception('A patient with this NIK already exists.');
      }
      if (e.code == '23503') {
        throw Exception('Doctor profile is missing. Please sign in again.');
      }
      if (e.code == '42501') {
        throw Exception('You do not have permission to add patient data.');
      }
      throw Exception('Failed to add patient: ${e.message}');
    }
  }
}

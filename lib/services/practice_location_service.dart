import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/practice_location.dart';
import 'doctor_service.dart';

class PracticeLocationService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  Future<List<PracticeLocation>> getLocations({bool onlyActive = false}) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      var query = _supabase
          .from('practice_locations')
          .select()
          .eq('doctor_id', doctorId);

      if (onlyActive) {
        query = query.eq('is_active', true);
      }

      final response = await query.order('created_at', ascending: false);
      final data = response as List<dynamic>;
      return data
          .map(
            (json) => PracticeLocation.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load practice locations: ${error.message}');
    }
  }

  Future<PracticeLocation> addLocation({
    required String name,
    required String type,
    String? address,
    bool isActive = true,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      final response = await _supabase
          .from('practice_locations')
          .insert({
            'doctor_id': doctorId,
            'name': name.trim(),
            'type': type,
            'address': address?.trim().isEmpty == true ? null : address?.trim(),
            'is_active': isActive,
          })
          .select()
          .single();

      return PracticeLocation.fromJson(response);
    } on PostgrestException catch (error) {
      throw Exception('Failed to add practice location: ${error.message}');
    }
  }

  Future<void> setLocationActive({
    required String locationId,
    required bool isActive,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      await _supabase
          .from('practice_locations')
          .update({'is_active': isActive})
          .eq('id', locationId)
          .eq('doctor_id', doctorId);
    } on PostgrestException catch (error) {
      throw Exception('Failed to update practice location: ${error.message}');
    }
  }
}

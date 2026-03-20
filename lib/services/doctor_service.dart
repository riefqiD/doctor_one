import 'package:supabase_flutter/supabase_flutter.dart';

class DoctorService {
  final SupabaseClient _supabase = Supabase.instance.client;

  Future<String> ensureDoctorProfile({User? user}) async {
    final currentUser = user ?? _supabase.auth.currentUser;
    if (currentUser == null) {
      throw const AuthException('No active user session');
    }

    final existingDoctor = await _supabase
        .from('doctors')
        .select('id')
        .eq('user_id', currentUser.id)
        .maybeSingle();

    if (existingDoctor != null && existingDoctor['id'] != null) {
      return existingDoctor['id'] as String;
    }

    final fullName =
        _extractName(currentUser.userMetadata) ?? currentUser.email ?? 'Doctor';

    try {
      final createdDoctor = await _supabase
          .from('doctors')
          .insert({'user_id': currentUser.id, 'full_name': fullName})
          .select('id')
          .single();

      return createdDoctor['id'] as String;
    } on PostgrestException catch (error) {
      if (error.code == '23505') {
        final doctor = await _supabase
            .from('doctors')
            .select('id')
            .eq('user_id', currentUser.id)
            .single();
        return doctor['id'] as String;
      }
      rethrow;
    }
  }

  Future<String> resolveCurrentDoctorId() async {
    return ensureDoctorProfile();
  }

  String? _extractName(Map<String, dynamic>? metadata) {
    if (metadata == null) return null;
    final candidates = [
      metadata['full_name'],
      metadata['name'],
      metadata['given_name'],
    ];

    for (final candidate in candidates) {
      if (candidate is String && candidate.trim().isNotEmpty) {
        return candidate.trim();
      }
    }
    return null;
  }
}

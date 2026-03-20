import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/follow_up_item.dart';
import 'doctor_service.dart';

class FollowUpService {
  final SupabaseClient _supabase = Supabase.instance.client;
  final DoctorService _doctorService = DoctorService();

  Future<List<FollowUpItem>> getThisWeekPendingFollowUps({
    DateTime? now,
    int limit = 20,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final currentDate = _dateOnlyDate(now ?? DateTime.now());
    final endOfWeek = _startOfWeek(currentDate).add(const Duration(days: 6));

    try {
      final response = await _supabase
          .from('follow_ups')
          .select(
            'id, patient_id, target_date, reason, status, patients(full_name, nik)',
          )
          .eq('doctor_id', doctorId)
          .eq('status', 'pending')
          .gte('target_date', _dateOnly(currentDate))
          .lte('target_date', _dateOnly(endOfWeek))
          .order('target_date', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load this week follow-ups: ${error.message}');
    }
  }

  Future<List<FollowUpItem>> getNextWeekPendingFollowUps({
    DateTime? now,
    int limit = 20,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final currentDate = _dateOnlyDate(now ?? DateTime.now());
    final startOfNextWeek = _startOfWeek(
      currentDate,
    ).add(const Duration(days: 7));
    final endOfNextWeek = startOfNextWeek.add(const Duration(days: 6));

    try {
      final response = await _supabase
          .from('follow_ups')
          .select(
            'id, patient_id, target_date, reason, status, patients(full_name, nik)',
          )
          .eq('doctor_id', doctorId)
          .eq('status', 'pending')
          .gte('target_date', _dateOnly(startOfNextWeek))
          .lte('target_date', _dateOnly(endOfNextWeek))
          .order('target_date', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load next week follow-ups: ${error.message}');
    }
  }

  Future<List<FollowUpItem>> getTodayPendingFollowUps({
    DateTime? now,
    int limit = 20,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final today = _dateOnly(now ?? DateTime.now());

    try {
      final response = await _supabase
          .from('follow_ups')
          .select(
            'id, patient_id, target_date, reason, status, patients(full_name, nik)',
          )
          .eq('doctor_id', doctorId)
          .eq('status', 'pending')
          .eq('target_date', today)
          .order('target_date', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load today follow-ups: ${error.message}');
    }
  }

  Future<List<FollowUpItem>> getOverduePendingFollowUps({
    DateTime? now,
    int limit = 20,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final today = _dateOnly(now ?? DateTime.now());

    try {
      final response = await _supabase
          .from('follow_ups')
          .select(
            'id, patient_id, target_date, reason, status, patients(full_name, nik)',
          )
          .eq('doctor_id', doctorId)
          .eq('status', 'pending')
          .lt('target_date', today)
          .order('target_date', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception('Failed to load overdue follow-ups: ${error.message}');
    }
  }

  Future<void> markFollowUpCompleted(String followUpId) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    try {
      await _supabase
          .from('follow_ups')
          .update({'status': 'completed'})
          .eq('id', followUpId)
          .eq('doctor_id', doctorId);
    } on PostgrestException catch (error) {
      throw Exception('Failed to update follow-up status: ${error.message}');
    }
  }

  Future<List<FollowUpItem>> getPendingFollowUpsInRange({
    required DateTime startDate,
    required DateTime endDate,
    int limit = 500,
  }) async {
    final doctorId = await _doctorService.resolveCurrentDoctorId();
    final start = _dateOnly(_dateOnlyDate(startDate));
    final end = _dateOnly(_dateOnlyDate(endDate));

    try {
      final response = await _supabase
          .from('follow_ups')
          .select(
            'id, patient_id, target_date, reason, status, patients(full_name, nik)',
          )
          .eq('doctor_id', doctorId)
          .eq('status', 'pending')
          .gte('target_date', start)
          .lte('target_date', end)
          .order('target_date', ascending: true)
          .limit(limit);

      final data = response as List<dynamic>;
      return data
          .map((item) => FollowUpItem.fromJson(item as Map<String, dynamic>))
          .toList();
    } on PostgrestException catch (error) {
      throw Exception(
        'Failed to load pending follow-ups in range: ${error.message}',
      );
    }
  }

  String _dateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  DateTime _dateOnlyDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  DateTime _startOfWeek(DateTime date) {
    final normalized = _dateOnlyDate(date);
    final dayOffset = normalized.weekday - DateTime.monday;
    return normalized.subtract(Duration(days: dayOffset));
  }
}

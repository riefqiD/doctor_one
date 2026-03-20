import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/follow_up_item.dart';
import '../../services/follow_up_service.dart';
import '../auth/auth_service.dart';
import '../auth/login_screen.dart';
import '../follow_ups/follow_up_detail_screen.dart';
import '../patients/add_patient_screen.dart';
import '../patients/patient_list_screen.dart';
import '../practice_locations/practice_locations_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final FollowUpService _followUpService = FollowUpService();

  List<FollowUpItem> _thisWeekFollowUps = [];
  List<FollowUpItem> _nextWeekFollowUps = [];
  List<FollowUpItem> _overdueFollowUps = [];
  List<_DailyFollowUpCount> _weeklyChartData = [];

  bool _isLoading = true;
  bool _isFabExpanded = false;

  @override
  void initState() {
    super.initState();
    _loadInitialData();
  }

  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    try {
      final today = _dateOnlyDate(DateTime.now());
      final endDate = today.add(const Duration(days: 6));

      final results = await Future.wait<dynamic>([
        _followUpService.getThisWeekPendingFollowUps(),
        _followUpService.getNextWeekPendingFollowUps(),
        _followUpService.getOverduePendingFollowUps(),
        _followUpService.getPendingFollowUpsInRange(
          startDate: today,
          endDate: endDate,
          limit: 1000,
        ),
      ]);

      if (!mounted) return;
      final chartSource = results[3] as List<FollowUpItem>;
      setState(() {
        _thisWeekFollowUps = results[0] as List<FollowUpItem>;
        _nextWeekFollowUps = results[1] as List<FollowUpItem>;
        _overdueFollowUps = results[2] as List<FollowUpItem>;
        _weeklyChartData = _buildDailyChartData(
          followUps: chartSource,
          startDate: today,
          dayCount: 7,
        );
      });
    } catch (error) {
      _showError('Failed to load dashboard data: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshFollowUps() async {
    try {
      final thisWeek = await _followUpService.getThisWeekPendingFollowUps();
      final nextWeek = await _followUpService.getNextWeekPendingFollowUps();
      final overdue = await _followUpService.getOverduePendingFollowUps();
      final today = _dateOnlyDate(DateTime.now());
      final chartSource = await _followUpService.getPendingFollowUpsInRange(
        startDate: today,
        endDate: today.add(const Duration(days: 6)),
        limit: 1000,
      );

      if (!mounted) return;
      setState(() {
        _thisWeekFollowUps = thisWeek;
        _nextWeekFollowUps = nextWeek;
        _overdueFollowUps = overdue;
        _weeklyChartData = _buildDailyChartData(
          followUps: chartSource,
          startDate: today,
          dayCount: 7,
        );
      });
    } catch (error) {
      _showError('Failed to refresh follow-ups: $error');
    }
  }

  Future<void> _openFollowUpDetail() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const FollowUpDetailScreen()),
    );
    await _refreshFollowUps();
  }

  Future<void> _openAddPatient() async {
    _collapseFab();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const AddPatientScreen()));
    await _refreshFollowUps();
  }

  Future<void> _openPatientList() async {
    _collapseFab();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PatientListScreen()));
    await _refreshFollowUps();
  }

  Future<void> _openPracticeLocations() async {
    _collapseFab();
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const PracticeLocationsScreen()),
    );
    await _refreshFollowUps();
  }

  List<FollowUpItem> get _followUpPreviewItems {
    final overdueIds = _overdueFollowUps.map((item) => item.id).toSet();
    final thisWeekIds = _thisWeekFollowUps.map((item) => item.id).toSet();

    final merged = [
      ..._overdueFollowUps,
      ..._thisWeekFollowUps,
      ..._nextWeekFollowUps,
    ];

    final seen = <String>{};
    final unique = <FollowUpItem>[];
    for (final item in merged) {
      if (seen.add(item.id)) {
        unique.add(item);
      }
    }

    int priority(FollowUpItem item) {
      if (overdueIds.contains(item.id)) return 0;
      if (thisWeekIds.contains(item.id)) return 1;
      return 2;
    }

    unique.sort((a, b) {
      final pa = priority(a);
      final pb = priority(b);
      if (pa != pb) return pa.compareTo(pb);
      return a.targetDate.compareTo(b.targetDate);
    });

    return unique.take(3).toList();
  }

  bool _isOverdue(FollowUpItem item) {
    return _overdueFollowUps.any((entry) => entry.id == item.id);
  }

  List<_DailyFollowUpCount> _buildDailyChartData({
    required List<FollowUpItem> followUps,
    required DateTime startDate,
    required int dayCount,
  }) {
    final normalizedStart = _dateOnlyDate(startDate);
    final grouped = <String, Set<String>>{};

    for (var i = 0; i < dayCount; i++) {
      final date = normalizedStart.add(Duration(days: i));
      grouped[_dateOnly(date)] = <String>{};
    }

    for (final item in followUps) {
      final target = _dateOnlyDate(item.targetDate);
      final key = _dateOnly(target);
      if (!grouped.containsKey(key)) continue;
      grouped[key]!.add(item.patientId);
    }

    return List.generate(dayCount, (index) {
      final date = normalizedStart.add(Duration(days: index));
      final key = _dateOnly(date);
      final total = grouped[key]?.length ?? 0;
      return _DailyFollowUpCount(date: date, totalPatients: total);
    });
  }

  DateTime _dateOnlyDate(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }

  String _dateOnly(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _weekdayLabel(DateTime date) {
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return labels[date.weekday - 1];
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$d/$m/$y';
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    await AuthService().signOut();
    if (!context.mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  void _toggleFab() {
    setState(() => _isFabExpanded = !_isFabExpanded);
  }

  void _collapseFab() {
    if (!_isFabExpanded) return;
    setState(() => _isFabExpanded = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Doctor One'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => _handleLogout(context),
            tooltip: 'Sign Out',
          ),
        ],
      ),
      body: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onTap: _collapseFab,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _loadInitialData,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(8),
                  children: [_buildFollowUpSection()],
                ),
              ),
      ),
      floatingActionButton: _buildSpeedDialFab(),
    );
  }

  Widget _buildFollowUpSection() {
    final totalThisWeek = _thisWeekFollowUps.length;
    final totalNextWeek = _nextWeekFollowUps.length;
    final totalOverdue = _overdueFollowUps.length;
    final previewItems = _followUpPreviewItems;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.event_note, color: Colors.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Follow-up Reminders',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton(
                  onPressed: _openFollowUpDetail,
                  child: const Text('See all follow-ups'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'This Week: $totalThisWeek | Next Week: $totalNextWeek | Overdue: $totalOverdue',
            ),
            const SizedBox(height: 10),
            _buildFollowUpChart(),
            const SizedBox(height: 12),
            if (previewItems.isEmpty)
              const Text('No pending follow-ups.')
            else
              ...previewItems.map((item) {
                final reason = (item.reason ?? '').trim();
                final overdue = _isOverdue(item);
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: overdue ? Colors.red.shade50 : Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.patientName,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      if ((item.patientNik ?? '').trim().isNotEmpty)
                        Text('NIK: ${item.patientNik!.trim()}'),
                      Text('Target: ${_formatDate(item.targetDate)}'),
                      if (reason.isNotEmpty) Text('Reason: $reason'),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildFollowUpChart() {
    if (_weeklyChartData.isEmpty) {
      return const SizedBox.shrink();
    }

    final maxValue = _weeklyChartData.fold<int>(
      0,
      (max, item) => math.max(max, item.totalPatients),
    );

    final today = _dateOnlyDate(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        color: Colors.teal.withValues(alpha: 0.05),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '7-Day Follow-up Patients',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: _weeklyChartData.map((item) {
                final isToday = _dateOnlyDate(item.date) == today;
                final barHeight = maxValue == 0
                    ? 4.0
                    : math.max(
                        (item.totalPatients / maxValue) * 90.0,
                        10.0,
                      ).toDouble();

                return Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(
                        '${item.totalPatients}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Container(
                        width: 20,
                        height: barHeight,
                        decoration: BoxDecoration(
                          color: isToday ? Colors.teal : Colors.teal.shade300,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _weekdayLabel(item.date),
                        style: const TextStyle(fontSize: 11),
                      ),
                      Text(
                        '${item.date.day}/${item.date.month}',
                        style: TextStyle(
                          fontSize: 10,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedDialFab() {
    return SizedBox(
      width: 240,
      height: 220,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.bottomRight,
        children: [
          _buildSpeedDialAction(
            index: 0,
            icon: Icons.person_add,
            label: 'Add New Patient',
            onPressed: _openAddPatient,
          ),
          _buildSpeedDialAction(
            index: 1,
            icon: Icons.list_alt,
            label: 'Patient List',
            onPressed: _openPatientList,
          ),
          _buildSpeedDialAction(
            index: 2,
            icon: Icons.location_city,
            label: 'Practice Location',
            onPressed: _openPracticeLocations,
          ),
          FloatingActionButton(
            heroTag: 'dashboard-main-fab',
            onPressed: _toggleFab,
            child: AnimatedRotation(
              duration: const Duration(milliseconds: 180),
              turns: _isFabExpanded ? 0.125 : 0,
              child: Icon(_isFabExpanded ? Icons.close : Icons.menu),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpeedDialAction({
    required int index,
    required IconData icon,
    required String label,
    required Future<void> Function() onPressed,
  }) {
    final bottom = 72.0 + (index * 56.0);

    return Positioned(
      right: 0,
      bottom: bottom,
      child: IgnorePointer(
        ignoring: !_isFabExpanded,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 180),
          opacity: _isFabExpanded ? 1 : 0,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  label,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              const SizedBox(width: 8),
              FloatingActionButton.small(
                heroTag: 'dashboard-fab-$index',
                onPressed: () async {
                  await onPressed();
                },
                child: Icon(icon),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyFollowUpCount {
  final DateTime date;
  final int totalPatients;

  _DailyFollowUpCount({required this.date, required this.totalPatients});
}

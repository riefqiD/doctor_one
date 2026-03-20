import 'package:flutter/material.dart';

import '../../models/follow_up_item.dart';
import '../../services/follow_up_service.dart';
import '../../services/patient_service.dart';
import '../patients/patient_timeline_screen.dart';

class FollowUpDetailScreen extends StatefulWidget {
  const FollowUpDetailScreen({super.key});

  @override
  State<FollowUpDetailScreen> createState() => _FollowUpDetailScreenState();
}

class _FollowUpDetailScreenState extends State<FollowUpDetailScreen> {
  final FollowUpService _followUpService = FollowUpService();
  final PatientService _patientService = PatientService();
  final TextEditingController _searchController = TextEditingController();

  List<FollowUpItem> _thisWeekFollowUps = [];
  List<FollowUpItem> _nextWeekFollowUps = [];
  List<FollowUpItem> _overdueFollowUps = [];

  bool _isLoading = true;
  String _selectedFilter = 'this_week';
  String? _updatingFollowUpId;

  @override
  void initState() {
    super.initState();
    _loadFollowUps();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFollowUps() async {
    setState(() => _isLoading = true);
    try {
      final results = await Future.wait<dynamic>([
        _followUpService.getThisWeekPendingFollowUps(),
        _followUpService.getNextWeekPendingFollowUps(),
        _followUpService.getOverduePendingFollowUps(),
      ]);

      if (!mounted) return;
      setState(() {
        _thisWeekFollowUps = results[0] as List<FollowUpItem>;
        _nextWeekFollowUps = results[1] as List<FollowUpItem>;
        _overdueFollowUps = results[2] as List<FollowUpItem>;
      });
    } catch (error) {
      _showError('Failed to load follow-ups: $error');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _markCompleted(FollowUpItem item) async {
    setState(() => _updatingFollowUpId = item.id);
    try {
      await _followUpService.markFollowUpCompleted(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Follow-up for ${item.patientName} marked as completed.'),
          backgroundColor: Colors.green,
        ),
      );
      await _loadFollowUps();
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _updatingFollowUpId = null);
    }
  }

  Future<void> _openPatientTimeline(FollowUpItem item) async {
    try {
      final patient = await _patientService.getPatientById(item.patientId);
      if (!mounted) return;
      if (patient == null) {
        _showError('Patient record is not accessible in this workspace.');
        return;
      }

      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => PatientTimelineScreen(patient: patient),
        ),
      );
      await _loadFollowUps();
    } catch (error) {
      _showError('Failed to open patient timeline: $error');
    }
  }

  List<FollowUpItem> get _visibleFollowUps {
    List<FollowUpItem> base;
    if (_selectedFilter == 'next_week') {
      base = _nextWeekFollowUps;
    } else if (_selectedFilter == 'overdue') {
      base = _overdueFollowUps;
    } else {
      base = _thisWeekFollowUps;
    }

    final keyword = _searchController.text.trim().toLowerCase();
    if (keyword.isEmpty) return base;

    return base.where((item) {
      final haystack = [
        item.patientName,
        item.patientNik ?? '',
        item.reason ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  bool _isOverdue(FollowUpItem item) {
    return _overdueFollowUps.any((entry) => entry.id == item.id);
  }

  String _formatDate(DateTime date) {
    final d = date.day.toString().padLeft(2, '0');
    final m = date.month.toString().padLeft(2, '0');
    final y = date.year.toString().padLeft(4, '0');
    return '$d/$m/$y';
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Follow-up Detail')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadFollowUps,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Text(
                    'This Week: ${_thisWeekFollowUps.length} | Next Week: ${_nextWeekFollowUps.length} | Overdue: ${_overdueFollowUps.length}',
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('This Week'),
                        selected: _selectedFilter == 'this_week',
                        onSelected: (_) {
                          setState(() => _selectedFilter = 'this_week');
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Next Week'),
                        selected: _selectedFilter == 'next_week',
                        onSelected: (_) {
                          setState(() => _selectedFilter = 'next_week');
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Overdue'),
                        selected: _selectedFilter == 'overdue',
                        onSelected: (_) {
                          setState(() => _selectedFilter = 'overdue');
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _searchController,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Search follow-up',
                      hintText: 'Patient name, NIK, reason',
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchController.text.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {});
                              },
                              icon: const Icon(Icons.clear),
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_visibleFollowUps.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No pending follow-ups for this filter.'),
                      ),
                    )
                  else
                    ..._visibleFollowUps
                        .map((item) => _buildFollowUpItem(item, _isOverdue(item))),
                ],
              ),
            ),
    );
  }

  Widget _buildFollowUpItem(FollowUpItem item, bool overdue) {
    final reason = (item.reason ?? '').trim();
    final isUpdating = _updatingFollowUpId == item.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: overdue ? Colors.red.shade50 : Colors.blue.shade50,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.patientName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if ((item.patientNik ?? '').trim().isNotEmpty)
                    Text('NIK: ${item.patientNik!.trim()}'),
                  Text('Target: ${_formatDate(item.targetDate)}'),
                  if (reason.isNotEmpty) Text('Reason: $reason'),
                ],
              ),
            ),
            Column(
              children: [
                IconButton(
                  tooltip: 'Open patient',
                  onPressed: () => _openPatientTimeline(item),
                  icon: const Icon(Icons.open_in_new),
                ),
                IconButton(
                  tooltip: 'Mark completed',
                  onPressed: isUpdating ? null : () => _markCompleted(item),
                  icon: isUpdating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_circle_outline),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

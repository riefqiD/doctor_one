import 'package:flutter/material.dart';

import '../../models/medication_record.dart';
import '../../models/patient.dart';
import '../../models/problem_item.dart';
import '../../models/visit.dart';
import '../../services/medication_service.dart';
import '../../services/problem_service.dart';
import '../../services/visit_service.dart';
import '../visits/add_visit_screen.dart';

class PatientTimelineScreen extends StatefulWidget {
  const PatientTimelineScreen({required this.patient, super.key});

  final Patient patient;

  @override
  State<PatientTimelineScreen> createState() => _PatientTimelineScreenState();
}

class _PatientTimelineScreenState extends State<PatientTimelineScreen>
    with SingleTickerProviderStateMixin {
  final VisitService _visitService = VisitService();
  final MedicationService _medicationService = MedicationService();
  final ProblemService _problemService = ProblemService();

  final TextEditingController _globalSearchController = TextEditingController();

  late final TabController _tabController;

  List<Visit> _visits = [];
  List<MedicationRecord> _activeMedications = [];
  List<MedicationRecord> _medicationHistory = [];
  List<ProblemItem> _problems = [];

  DateTime? _nextFollowUpDate;
  String _selectedLocationFilter = 'all';
  String _selectedStatusFilter = 'all';
  DateTimeRange? _visitDateRange;
  bool _isLoading = true;

  int _activeTabIndex = 0;
  String _selectedMedicationTab = 'active';
  String _selectedProblemFilter = 'active';
  String? _updatingMedicationId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(_handleTabChange);
    _loadData();
  }

  @override
  void dispose() {
    _globalSearchController.dispose();
    _tabController.removeListener(_handleTabChange);
    _tabController.dispose();
    super.dispose();
  }

  void _handleTabChange() {
    if (_activeTabIndex == _tabController.index) return;
    setState(() => _activeTabIndex = _tabController.index);
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final patientId = widget.patient.id;
      final visitsFuture = _visitService.getPatientVisits(patientId);
      final activeMedsFuture = _medicationService.getActiveMedications(patientId);
      final historyMedsFuture = _medicationService.getMedicationHistory(patientId);
      final problemsFuture = _problemService.getProblems(patientId);
      final followUpFuture = _visitService.getNextPendingFollowUpDate(patientId);

      final visits = await visitsFuture;
      final activeMeds = await activeMedsFuture;
      final historyMeds = await historyMedsFuture;
      final problems = await problemsFuture;
      final followUp = await followUpFuture;

      if (!mounted) return;
      setState(() {
        _visits = visits;
        _activeMedications = activeMeds;
        _medicationHistory = historyMeds;
        _problems = problems;
        _nextFollowUpDate = followUp;
      });
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _refreshMedicationData() async {
    try {
      final activeMeds = await _medicationService.getActiveMedications(
        widget.patient.id,
      );
      final historyMeds = await _medicationService.getMedicationHistory(
        widget.patient.id,
      );

      if (!mounted) return;
      setState(() {
        _activeMedications = activeMeds;
        _medicationHistory = historyMeds;
      });
    } catch (error) {
      _showError(error.toString());
    }
  }

  Future<void> _refreshProblems() async {
    try {
      final problems = await _problemService.getProblems(widget.patient.id);
      if (!mounted) return;
      setState(() => _problems = problems);
    } catch (error) {
      _showError(error.toString());
    }
  }

  int _calculateAge(DateTime dob) {
    final today = DateTime.now();
    var age = today.year - dob.year;
    final hasBirthdayPassed =
        today.month > dob.month ||
        (today.month == dob.month && today.day >= dob.day);
    if (!hasBirthdayPassed) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  bool _isFollowUpOverdue(DateTime date) {
    final now = DateTime.now();
    final onlyDateNow = DateTime(now.year, now.month, now.day);
    final onlyDateTarget = DateTime(date.year, date.month, date.day);
    return onlyDateTarget.isBefore(onlyDateNow);
  }

  String _formatDate(DateTime date) {
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final year = date.year.toString();
    return '$day/$month/$year';
  }

  String _formatDateTime(DateTime date) {
    final datePart = _formatDate(date);
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$datePart $hour:$minute';
  }

  String _formatMedicationSummary(MedicationRecord item) {
    final parts = [
      item.medicationName,
      item.dosage,
      item.frequency,
    ].where((text) => text.trim().isNotEmpty).toList();
    return parts.join(' | ');
  }

  Future<void> _openAddVisit() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AddVisitScreen(
          patientId: widget.patient.id,
          patientName: widget.patient.fullName,
        ),
      ),
    );

    if (saved == true) {
      _loadData();
    }
  }

  Future<void> _selectVisitDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      initialDateRange: _visitDateRange,
    );
    if (picked == null || !mounted) return;
    setState(() => _visitDateRange = picked);
  }

  void _clearVisitFilters() {
    setState(() {
      _selectedLocationFilter = 'all';
      _selectedStatusFilter = 'all';
      _visitDateRange = null;
    });
  }

  List<Visit> get _filteredVisits {
    final keyword = _globalSearchController.text.trim().toLowerCase();
    final range = _visitDateRange;

    return _visits.where((visit) {
      if (_selectedLocationFilter != 'all' &&
          visit.practiceLocationId != _selectedLocationFilter) {
        return false;
      }

      if (_selectedStatusFilter != 'all' &&
          visit.status.toLowerCase() != _selectedStatusFilter) {
        return false;
      }

      if (range != null) {
        final visitDay = DateTime(
          visit.visitDate.year,
          visit.visitDate.month,
          visit.visitDate.day,
        );
        final start = DateTime(
          range.start.year,
          range.start.month,
          range.start.day,
        );
        final end = DateTime(range.end.year, range.end.month, range.end.day);
        if (visitDay.isBefore(start) || visitDay.isAfter(end)) {
          return false;
        }
      }

      if (keyword.isEmpty) return true;

      final haystack = [
        visit.chiefComplaint,
        visit.primaryDiagnosis ?? '',
        visit.doctorNotes ?? '',
        visit.visitType ?? '',
        visit.practiceLocationName ?? '',
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  List<MedicationRecord> get _visibleMedications {
    final keyword = _globalSearchController.text.trim().toLowerCase();
    final base = _selectedMedicationTab == 'history'
        ? _medicationHistory
        : _activeMedications;

    if (keyword.isEmpty) return base;

    return base.where((item) {
      final haystack = [
        item.medicationName,
        item.dosage,
        item.frequency,
        item.instructions ?? '',
        item.status,
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  List<ProblemItem> get _visibleProblems {
    final keyword = _globalSearchController.text.trim().toLowerCase();

    final filteredByStatus = _problems.where((item) {
      return item.status.trim().toLowerCase() ==
          _selectedProblemFilter.toLowerCase();
    });

    if (keyword.isEmpty) {
      return filteredByStatus.toList();
    }

    return filteredByStatus.where((item) {
      final haystack = [
        item.diagnosisName,
        item.notes ?? '',
        item.status,
      ].join(' ').toLowerCase();
      return haystack.contains(keyword);
    }).toList();
  }

  List<DropdownMenuItem<String>> _buildLocationFilterItems() {
    final map = <String, String>{};
    for (final visit in _visits) {
      final id = visit.practiceLocationId;
      final label = (visit.practiceLocationName ?? '').trim();
      if (id.isEmpty) continue;
      map[id] = label.isEmpty ? id : label;
    }

    final entries = map.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));

    return [
      const DropdownMenuItem(value: 'all', child: Text('All Locations')),
      ...entries.map(
        (entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value)),
      ),
    ];
  }

  List<DropdownMenuItem<String>> _buildStatusFilterItems() {
    final statuses =
        _visits
            .map((visit) => visit.status.trim().toLowerCase())
            .where((status) => status.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

    return [
      const DropdownMenuItem(value: 'all', child: Text('All Status')),
      ...statuses.map(
        (status) => DropdownMenuItem(
          value: status,
          child: Text(status[0].toUpperCase() + status.substring(1)),
        ),
      ),
    ];
  }

  Future<void> _markMedicationCompleted(MedicationRecord item) async {
    await _updateMedicationStatus(item: item, status: 'completed');
  }

  Future<void> _markMedicationStopped(MedicationRecord item) async {
    await _updateMedicationStatus(item: item, status: 'stopped');
  }

  Future<void> _updateMedicationStatus({
    required MedicationRecord item,
    required String status,
  }) async {
    final action = status == 'completed' ? 'complete' : 'stop';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm action'),
        content: Text('Do you want to $action "${item.medicationName}"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    setState(() => _updatingMedicationId = item.id);
    try {
      if (status == 'completed') {
        await _medicationService.markCompleted(item.id);
      } else {
        await _medicationService.markStopped(item.id);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Medication "${item.medicationName}" updated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _refreshMedicationData();
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _updatingMedicationId = null);
    }
  }

  Future<void> _changeRegimen(MedicationRecord item) async {
    final result = await _showRegimenDialog(item);
    if (result == null) return;

    setState(() => _updatingMedicationId = item.id);
    try {
      await _medicationService.changeRegimen(
        medicationId: item.id,
        medicationName: item.medicationName,
        dosage: result.dosage,
        frequency: result.frequency,
        durationDays: result.durationDays,
        instructions: result.instructions,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Regimen for "${item.medicationName}" updated.'),
          backgroundColor: Colors.green,
        ),
      );
      await _refreshMedicationData();
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _updatingMedicationId = null);
    }
  }

  Future<_RegimenFormValue?> _showRegimenDialog(MedicationRecord item) async {
    final dosageController = TextEditingController(text: item.dosage);
    final frequencyController = TextEditingController(text: item.frequency);
    final durationController = TextEditingController(
      text: item.durationDays?.toString() ?? '',
    );
    final instructionController = TextEditingController(
      text: item.instructions ?? '',
    );

    String? errorText;

    final result = await showDialog<_RegimenFormValue>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Change Regimen'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: dosageController,
                      decoration: const InputDecoration(
                        labelText: 'Dosage *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: frequencyController,
                      decoration: const InputDecoration(
                        labelText: 'Frequency *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: durationController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration (days)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: instructionController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Instructions',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(errorText!, style: const TextStyle(color: Colors.red)),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final dosage = dosageController.text.trim();
                    final frequency = frequencyController.text.trim();
                    final durationRaw = durationController.text.trim();

                    if (dosage.isEmpty || frequency.isEmpty) {
                      setDialogState(() {
                        errorText = 'Dosage and frequency are required.';
                      });
                      return;
                    }

                    int? durationDays;
                    if (durationRaw.isNotEmpty) {
                      final parsed = int.tryParse(durationRaw);
                      if (parsed == null || parsed <= 0) {
                        setDialogState(() {
                          errorText =
                              'Duration must be a positive number when filled.';
                        });
                        return;
                      }
                      durationDays = parsed;
                    }

                    Navigator.of(context).pop(
                      _RegimenFormValue(
                        dosage: dosage,
                        frequency: frequency,
                        durationDays: durationDays,
                        instructions: instructionController.text.trim(),
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    dosageController.dispose();
    frequencyController.dispose();
    durationController.dispose();
    instructionController.dispose();
    return result;
  }

  Future<void> _addProblem() async {
    final form = await _showProblemFormDialog();
    if (form == null) return;

    try {
      await _problemService.addProblem(
        patientId: widget.patient.id,
        diagnosisName: form.diagnosisName,
        status: form.status,
        startDate: form.startDate,
        endDate: form.endDate,
        notes: form.notes,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Problem added successfully.'),
          backgroundColor: Colors.green,
        ),
      );
      await _refreshProblems();
    } catch (error) {
      _showError(error.toString());
    }
  }

  Future<void> _editProblem(ProblemItem item) async {
    final form = await _showProblemFormDialog(initial: item);
    if (form == null) return;

    try {
      await _problemService.updateProblem(
        ProblemItem(
          id: item.id,
          patientId: item.patientId,
          diagnosisName: form.diagnosisName,
          status: form.status,
          startDate: form.startDate,
          endDate: form.endDate,
          notes: form.notes,
          createdAt: item.createdAt,
        ),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Problem updated successfully.'),
          backgroundColor: Colors.green,
        ),
      );
      await _refreshProblems();
    } catch (error) {
      _showError(error.toString());
    }
  }

  Future<void> _deleteProblem(ProblemItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete problem'),
        content: Text('Delete "${item.diagnosisName}" permanently?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await _problemService.deleteProblem(item.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Problem deleted.'),
          backgroundColor: Colors.green,
        ),
      );
      await _refreshProblems();
    } catch (error) {
      _showError(error.toString());
    }
  }

  Future<_ProblemFormValue?> _showProblemFormDialog({
    ProblemItem? initial,
  }) async {
    final diagnosisController = TextEditingController(
      text: initial?.diagnosisName ?? '',
    );
    final notesController = TextEditingController(text: initial?.notes ?? '');

    var status = initial?.status ?? 'active';
    DateTime? startDate = initial?.startDate;
    DateTime? endDate = initial?.endDate;
    String? errorText;

    final result = await showDialog<_ProblemFormValue>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> pickDate({required bool isStart}) async {
              final picked = await showDatePicker(
                context: context,
                initialDate:
                    (isStart ? startDate : endDate) ?? DateTime.now(),
                firstDate: DateTime(1900),
                lastDate: DateTime(2100),
              );
              if (picked == null) return;
              setDialogState(() {
                if (isStart) {
                  startDate = picked;
                } else {
                  endDate = picked;
                }
              });
            }

            return AlertDialog(
              title: Text(initial == null ? 'Add Problem' : 'Edit Problem'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: diagnosisController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Diagnosis / Problem *',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue: status,
                      decoration: const InputDecoration(
                        labelText: 'Status',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'active',
                          child: Text('Active'),
                        ),
                        DropdownMenuItem(
                          value: 'monitoring',
                          child: Text('Monitoring'),
                        ),
                        DropdownMenuItem(
                          value: 'resolved',
                          child: Text('Resolved'),
                        ),
                      ],
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => status = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickDate(isStart: true),
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              startDate == null
                                  ? 'Start Date'
                                  : _formatDate(startDate!),
                            ),
                          ),
                        ),
                        if (startDate != null)
                          IconButton(
                            onPressed: () {
                              setDialogState(() => startDate = null);
                            },
                            icon: const Icon(Icons.clear),
                            tooltip: 'Clear start date',
                          ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => pickDate(isStart: false),
                            icon: const Icon(Icons.calendar_today),
                            label: Text(
                              endDate == null
                                  ? 'End Date'
                                  : _formatDate(endDate!),
                            ),
                          ),
                        ),
                        if (endDate != null)
                          IconButton(
                            onPressed: () {
                              setDialogState(() => endDate = null);
                            },
                            icon: const Icon(Icons.clear),
                            tooltip: 'Clear end date',
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: notesController,
                      textCapitalization: TextCapitalization.sentences,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Notes',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () {
                    final diagnosis = diagnosisController.text.trim();
                    if (diagnosis.isEmpty) {
                      setDialogState(() {
                        errorText = 'Diagnosis is required.';
                      });
                      return;
                    }

                    if (startDate != null &&
                        endDate != null &&
                        endDate!.isBefore(startDate!)) {
                      setDialogState(() {
                        errorText =
                            'End date cannot be earlier than start date.';
                      });
                      return;
                    }

                    Navigator.of(context).pop(
                      _ProblemFormValue(
                        diagnosisName: diagnosis,
                        status: status,
                        startDate: startDate,
                        endDate: endDate,
                        notes: notesController.text.trim(),
                      ),
                    );
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    diagnosisController.dispose();
    notesController.dispose();
    return result;
  }

  Color _statusColor(String status) {
    final normalized = status.trim().toLowerCase();
    if (normalized == 'completed' || normalized == 'resolved') {
      return Colors.green;
    }
    if (normalized == 'stopped') {
      return Colors.orange;
    }
    if (normalized == 'monitoring') {
      return Colors.blue;
    }
    return Colors.teal;
  }

  String _statusLabel(String status) {
    final normalized = status.trim().toLowerCase();
    if (normalized.isEmpty) return '-';
    return '${normalized[0].toUpperCase()}${normalized.substring(1)}';
  }

  String _searchHintByTab() {
    if (_activeTabIndex == 0) {
      return 'Search medication (name, dosage, frequency)';
    }
    if (_activeTabIndex == 1) {
      return 'Search problem list (diagnosis, notes, status)';
    }
    return 'Search visit timeline (diagnosis, complaint, notes)';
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
      appBar: AppBar(title: Text(widget.patient.fullName)),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildPatientSummaryCard(),
                  const SizedBox(height: 12),
                  _buildClinicalAlertCard(),
                  const SizedBox(height: 12),
                  _buildStatsCard(),
                  const SizedBox(height: 12),
                  _buildSearchAndTabHeader(),
                  const SizedBox(height: 10),
                  _buildActiveTabContent(),
                ],
              ),
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddVisit,
        icon: const Icon(Icons.note_add),
        label: const Text('New Visit'),
      ),
    );
  }

  Widget _buildPatientSummaryCard() {
    final age = _calculateAge(widget.patient.dob);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.patient.fullName,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Text('NIK: ${widget.patient.nik}'),
            Text('${widget.patient.gender}, $age years old'),
            if ((widget.patient.phone ?? '').trim().isNotEmpty)
              Text('Phone: ${widget.patient.phone!.trim()}'),
          ],
        ),
      ),
    );
  }

  Widget _buildClinicalAlertCard() {
    final activeMedicationSummaries = _activeMedications
        .map(_formatMedicationSummary)
        .where((text) => text.trim().isNotEmpty)
        .toList();
    final activeProblems = _problems
        .where((item) => item.status.trim().toLowerCase() == 'active')
        .map((item) => item.diagnosisName)
        .toList();

    final hasAlerts =
        activeMedicationSummaries.isNotEmpty ||
        activeProblems.isNotEmpty ||
        _nextFollowUpDate != null;

    if (!hasAlerts) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('No active clinical alerts.'),
        ),
      );
    }

    final followUpDate = _nextFollowUpDate;
    final isOverdue = followUpDate != null && _isFollowUpOverdue(followUpDate);
    final followUpLabel = followUpDate == null
        ? null
        : isOverdue
        ? 'Overdue follow-up: ${_formatDate(followUpDate)}'
        : 'Next follow-up: ${_formatDate(followUpDate)}';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Clinical Alerts',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            if (activeMedicationSummaries.isNotEmpty) ...[
              const Text('Active medications:'),
              ...activeMedicationSummaries.take(5).map((item) => Text('- $item')),
              const SizedBox(height: 8),
            ],
            if (activeProblems.isNotEmpty) ...[
              const Text('Active problems:'),
              ...activeProblems.take(5).map((item) => Text('- $item')),
              const SizedBox(height: 8),
            ],
            if (followUpLabel != null)
              Text(
                followUpLabel,
                style: TextStyle(
                  color: isOverdue ? Colors.red : Colors.orange.shade700,
                  fontWeight: FontWeight.w600,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsCard() {
    final totalVisits = _visits.length;
    final firstVisit = totalVisits > 0 ? _visits.last.visitDate : null;
    final lastVisit = totalVisits > 0 ? _visits.first.visitDate : null;
    final totalLocations = _visits
        .map((visit) => visit.practiceLocationId)
        .toSet()
        .length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Care Statistics',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            Text('Total visits: $totalVisits'),
            Text('Total locations: $totalLocations'),
            Text(
              'First visit: ${firstVisit == null ? '-' : _formatDate(firstVisit)}',
            ),
            Text(
              'Last visit: ${lastVisit == null ? '-' : _formatDate(lastVisit)}',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchAndTabHeader() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            TextField(
              controller: _globalSearchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: 'Search',
                hintText: _searchHintByTab(),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _globalSearchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _globalSearchController.clear();
                          setState(() {});
                        },
                        icon: const Icon(Icons.clear),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 8),
            TabBar(
              controller: _tabController,
              tabs: const [
                Tab(text: 'Medication'),
                Tab(text: 'Problem List'),
                Tab(text: 'Visit Timeline'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActiveTabContent() {
    if (_activeTabIndex == 0) {
      return _buildMedicationTab();
    }
    if (_activeTabIndex == 1) {
      return _buildProblemTab();
    }
    return _buildVisitTab();
  }

  Widget _buildMedicationTab() {
    final medications = _visibleMedications;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Active'),
                  selected: _selectedMedicationTab == 'active',
                  onSelected: (_) {
                    setState(() => _selectedMedicationTab = 'active');
                  },
                ),
                ChoiceChip(
                  label: const Text('History'),
                  selected: _selectedMedicationTab == 'history',
                  onSelected: (_) {
                    setState(() => _selectedMedicationTab = 'history');
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (medications.isEmpty)
              Text(
                _selectedMedicationTab == 'active'
                    ? 'No active medications.'
                    : 'No medication history.',
              )
            else
              ...medications.map(_buildMedicationAccordionItem),
          ],
        ),
      ),
    );
  }

  Widget _buildMedicationAccordionItem(MedicationRecord item) {
    final status = item.status.trim().toLowerCase();
    final isActive = status == 'active';
    final isUpdating = _updatingMedicationId == item.id;

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          item.medicationName,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${item.dosage} | ${item.frequency} | ${_statusLabel(status)}',
          style: TextStyle(color: _statusColor(status)),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          if (isUpdating)
            const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: EdgeInsets.only(bottom: 8),
                child: SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Dosage: ${item.dosage}'),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Frequency: ${item.frequency}'),
          ),
          if (item.durationDays != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Duration: ${item.durationDays} days'),
            ),
          if ((item.instructions ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Instructions: ${item.instructions!.trim()}'),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Start: ${item.startDate == null ? '-' : _formatDate(item.startDate!)} | End: ${item.endDate == null ? '-' : _formatDate(item.endDate!)}',
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
          if (isActive) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: isUpdating ? null : () => _changeRegimen(item),
                  icon: const Icon(Icons.edit),
                  label: const Text('Change Regimen'),
                ),
                OutlinedButton.icon(
                  onPressed: isUpdating
                      ? null
                      : () => _markMedicationCompleted(item),
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('Mark Completed'),
                ),
                OutlinedButton.icon(
                  onPressed: isUpdating ? null : () => _markMedicationStopped(item),
                  icon: const Icon(Icons.stop_circle_outlined),
                  label: const Text('Mark Stopped'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildProblemTab() {
    final problems = _visibleProblems;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Problem List',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: _addProblem,
                  icon: const Icon(Icons.add),
                  tooltip: 'Add problem',
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Active'),
                  selected: _selectedProblemFilter == 'active',
                  onSelected: (_) {
                    setState(() => _selectedProblemFilter = 'active');
                  },
                ),
                ChoiceChip(
                  label: const Text('Monitoring'),
                  selected: _selectedProblemFilter == 'monitoring',
                  onSelected: (_) {
                    setState(() => _selectedProblemFilter = 'monitoring');
                  },
                ),
                ChoiceChip(
                  label: const Text('Resolved'),
                  selected: _selectedProblemFilter == 'resolved',
                  onSelected: (_) {
                    setState(() => _selectedProblemFilter = 'resolved');
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (problems.isEmpty)
              const Text('No problems for this status filter.')
            else
              ...problems.map(_buildProblemAccordionItem),
          ],
        ),
      ),
    );
  }

  Widget _buildProblemAccordionItem(ProblemItem item) {
    final status = item.status.trim().toLowerCase();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          item.diagnosisName,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          'Status: ${_statusLabel(status)}',
          style: TextStyle(
            color: _statusColor(status),
            fontWeight: FontWeight.w600,
          ),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Start: ${item.startDate == null ? '-' : _formatDate(item.startDate!)} | End: ${item.endDate == null ? '-' : _formatDate(item.endDate!)}',
            ),
          ),
          if ((item.notes ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Notes: ${item.notes!.trim()}'),
            ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _editProblem(item),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit'),
              ),
              OutlinedButton.icon(
                onPressed: () => _deleteProblem(item),
                icon: const Icon(Icons.delete_outline),
                label: const Text('Delete'),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildVisitTab() {
    return Column(
      children: [
        _buildVisitFilterCard(),
        const SizedBox(height: 8),
        if (_visits.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No visits yet. Tap + to create the first encounter.'),
            ),
          )
        else if (_filteredVisits.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('No visits match current filters.'),
            ),
          )
        else
          ..._filteredVisits.map(_buildVisitAccordionItem),
      ],
    );
  }

  Widget _buildVisitAccordionItem(Visit visit) {
    final locationName = (visit.practiceLocationName ?? '').trim();
    final diagnosis = (visit.primaryDiagnosis ?? '').trim();
    final visitType = (visit.visitType ?? '').trim();

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(
          _formatDateTime(visit.visitDate),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            if (visitType.isNotEmpty) visitType,
            visit.status,
            if (locationName.isNotEmpty) locationName,
          ].join(' | '),
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Chief complaint: ${visit.chiefComplaint}'),
          ),
          if (diagnosis.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Diagnosis: $diagnosis'),
            ),
          if ((visit.procedureAction ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Action: ${visit.procedureAction!.trim()}'),
            ),
          if ((visit.doctorNotes ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Notes: ${visit.doctorNotes!.trim()}'),
            ),
          if ((visit.historyIllness ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('History: ${visit.historyIllness!.trim()}'),
            ),
          if ((visit.physicalExam ?? '').trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text('Physical exam: ${visit.physicalExam!.trim()}'),
            ),
        ],
      ),
    );
  }

  Widget _buildVisitFilterCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Visit Filters',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton(
                  onPressed: _clearVisitFilters,
                  child: const Text('Reset'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('location-filter-$_selectedLocationFilter'),
                    initialValue: _selectedLocationFilter,
                    decoration: const InputDecoration(
                      labelText: 'Location',
                      border: OutlineInputBorder(),
                    ),
                    items: _buildLocationFilterItems(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedLocationFilter = value);
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    key: ValueKey('status-filter-$_selectedStatusFilter'),
                    initialValue: _selectedStatusFilter,
                    decoration: const InputDecoration(
                      labelText: 'Status',
                      border: OutlineInputBorder(),
                    ),
                    items: _buildStatusFilterItems(),
                    onChanged: (value) {
                      if (value == null) return;
                      setState(() => _selectedStatusFilter = value);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _selectVisitDateRange,
              icon: const Icon(Icons.date_range),
              label: Text(
                _visitDateRange == null
                    ? 'Set date range'
                    : '${_formatDate(_visitDateRange!.start)} - ${_formatDate(_visitDateRange!.end)}',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegimenFormValue {
  final String dosage;
  final String frequency;
  final int? durationDays;
  final String? instructions;

  _RegimenFormValue({
    required this.dosage,
    required this.frequency,
    this.durationDays,
    this.instructions,
  });
}

class _ProblemFormValue {
  final String diagnosisName;
  final String status;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? notes;

  _ProblemFormValue({
    required this.diagnosisName,
    required this.status,
    this.startDate,
    this.endDate,
    this.notes,
  });
}

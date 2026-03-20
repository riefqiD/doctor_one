import 'package:flutter/material.dart';

import '../../models/medication_input.dart';
import '../../models/practice_location.dart';
import '../../services/practice_location_service.dart';
import '../../services/problem_service.dart';
import '../../services/visit_service.dart';
import '../practice_locations/practice_locations_screen.dart';

class AddVisitScreen extends StatefulWidget {
  const AddVisitScreen({
    required this.patientId,
    required this.patientName,
    super.key,
  });

  final String patientId;
  final String patientName;

  @override
  State<AddVisitScreen> createState() => _AddVisitScreenState();
}

class _AddVisitScreenState extends State<AddVisitScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationService = PracticeLocationService();
  final _visitService = VisitService();
  final _problemService = ProblemService();

  final _chiefComplaintController = TextEditingController();
  final _historyController = TextEditingController();
  final _physicalExamController = TextEditingController();
  final _primaryDiagnosisController = TextEditingController();
  final _notesController = TextEditingController();
  final _followUpReasonController = TextEditingController();

  List<PracticeLocation> _locations = [];
  String? _selectedLocationId;
  String _selectedVisitType = 'control';
  bool _saveAsDraft = false;
  bool _quickAddPrimaryProblem = false;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPrefillingHistory = false;
  bool _historyAutoFilled = false;
  DateTime? _followUpDate;
  final List<_MedicationDraft> _medications = [];

  static const List<String> _visitTypes = [
    'new',
    'control',
    'teleconsultation',
  ];

  @override
  void initState() {
    super.initState();
    _loadLocations();
    _prefillHistoryForFollowUp();
    _addMedicationRow();
  }

  @override
  void dispose() {
    _chiefComplaintController.dispose();
    _historyController.dispose();
    _physicalExamController.dispose();
    _primaryDiagnosisController.dispose();
    _notesController.dispose();
    _followUpReasonController.dispose();
    for (final draft in _medications) {
      draft.dispose();
    }
    super.dispose();
  }

  Future<void> _loadLocations() async {
    setState(() => _isLoading = true);
    try {
      final locations = await _locationService.getLocations(onlyActive: true);
      if (!mounted) return;

      setState(() {
        _locations = locations;
        _selectedLocationId = locations.isNotEmpty
            ? locations.first.id
            : _selectedLocationId;
      });
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _saveVisit() async {
    if (!_formKey.currentState!.validate()) return;

    final locationId = _selectedLocationId;
    if (locationId == null || locationId.isEmpty) {
      _showError('Please select a practice location.');
      return;
    }

    final medications = _collectMedications();
    if (medications == null) return;

    setState(() => _isSaving = true);
    try {
      final primaryDiagnosis = _primaryDiagnosisController.text.trim();
      await _visitService.addVisit(
        patientId: widget.patientId,
        practiceLocationId: locationId,
        visitType: _selectedVisitType,
        chiefComplaint: _chiefComplaintController.text,
        historyIllness: _historyController.text,
        physicalExam: _physicalExamController.text,
        primaryDiagnosis: primaryDiagnosis,
        doctorNotes: _notesController.text,
        status: _saveAsDraft ? 'draft' : 'final',
        medications: medications,
        followUpDate: _followUpDate,
        followUpReason: _followUpReasonController.text,
      );

      var feedback = 'Visit saved successfully.';
      var color = Colors.green;
      if (_quickAddPrimaryProblem && primaryDiagnosis.isNotEmpty) {
        try {
          final inserted = await _problemService.addActiveProblemIfNotExists(
            patientId: widget.patientId,
            diagnosisName: primaryDiagnosis,
            startDate: DateTime.now(),
          );
          feedback = inserted
              ? 'Visit saved and problem list updated.'
              : 'Visit saved. Active problem already exists.';
        } catch (error) {
          feedback = 'Visit saved, but failed to update problem list: $error';
          color = Colors.orange;
        }
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(feedback),
          backgroundColor: color,
        ),
      );
      Navigator.of(context).pop(true);
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  List<MedicationInput>? _collectMedications() {
    final items = <MedicationInput>[];

    for (var index = 0; index < _medications.length; index++) {
      final draft = _medications[index];
      final name = draft.nameController.text.trim();
      final dosage = draft.dosageController.text.trim();
      final frequency = draft.frequencyController.text.trim();
      final durationRaw = draft.durationController.text.trim();
      final instructions = draft.instructionsController.text.trim();

      final hasAnyValue =
          name.isNotEmpty ||
          dosage.isNotEmpty ||
          frequency.isNotEmpty ||
          durationRaw.isNotEmpty ||
          instructions.isNotEmpty;

      if (!hasAnyValue) {
        continue;
      }

      if (name.isEmpty || dosage.isEmpty || frequency.isEmpty) {
        _showError(
          'Medication #${index + 1}: name, dosage, and frequency are required.',
        );
        return null;
      }

      int? durationDays;
      if (durationRaw.isNotEmpty) {
        durationDays = int.tryParse(durationRaw);
        if (durationDays == null || durationDays <= 0) {
          _showError(
            'Medication #${index + 1}: duration must be a positive number.',
          );
          return null;
        }
      }

      items.add(
        MedicationInput(
          medicationName: name,
          dosage: dosage,
          frequency: frequency,
          durationDays: durationDays,
          instructions: instructions.isEmpty ? null : instructions,
        ),
      );
    }

    return items;
  }

  bool _isFollowUpVisitType(String type) {
    return type == 'control' || type == 'teleconsultation';
  }

  Future<void> _prefillHistoryForFollowUp({bool force = false}) async {
    if (!_isFollowUpVisitType(_selectedVisitType)) return;
    if (!force && _historyController.text.trim().isNotEmpty) return;

    setState(() => _isPrefillingHistory = true);
    try {
      final previousHistory = await _visitService.getLatestHistoryIllness(
        widget.patientId,
      );
      if (!mounted || previousHistory == null || previousHistory.isEmpty) {
        return;
      }
      if (force || _historyController.text.trim().isEmpty) {
        _historyController.text = previousHistory;
        _historyController.selection = TextSelection.fromPosition(
          TextPosition(offset: _historyController.text.length),
        );
        setState(() => _historyAutoFilled = true);
      }
    } catch (_) {
      // Keep form usable even if autofill query fails.
    } finally {
      if (mounted) setState(() => _isPrefillingHistory = false);
    }
  }

  Future<void> _selectFollowUpDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _followUpDate ?? DateTime.now().add(const Duration(days: 7)),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;
    setState(() => _followUpDate = selected);
  }

  void _addMedicationRow() {
    setState(() {
      _medications.add(_MedicationDraft());
    });
  }

  void _removeMedicationRow(int index) {
    if (_medications.length == 1) {
      _medications[index].clear();
      setState(() {});
      return;
    }

    final draft = _medications.removeAt(index);
    draft.dispose();
    setState(() {});
  }

  String _formatVisitType(String type) {
    if (type.isEmpty) return type;
    return '${type[0].toUpperCase()}${type.substring(1)}';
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Visit')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.patientName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Create a structured encounter note.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 16),
                    if (_locations.isEmpty)
                      _buildNoLocationState(context)
                    else
                      _buildVisitForm(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildNoLocationState(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'No active practice location found.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add and activate at least one location before creating a visit.',
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PracticeLocationsScreen(),
                  ),
                );
                _loadLocations();
              },
              icon: const Icon(Icons.location_city),
              label: const Text('Manage Practice Locations'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisitForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          initialValue: _selectedLocationId,
          decoration: const InputDecoration(
            labelText: 'Practice Location *',
            border: OutlineInputBorder(),
          ),
          items: _locations
              .map(
                (location) => DropdownMenuItem(
                  value: location.id,
                  child: Text(location.name),
                ),
              )
              .toList(),
          onChanged: (value) => setState(() => _selectedLocationId = value),
          validator: (value) =>
              value == null ? 'Please select a practice location.' : null,
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _selectedVisitType,
          decoration: const InputDecoration(
            labelText: 'Visit Type',
            border: OutlineInputBorder(),
          ),
          items: _visitTypes
              .map(
                (type) => DropdownMenuItem(
                  value: type,
                  child: Text(_formatVisitType(type)),
                ),
              )
              .toList(),
          onChanged: (value) {
            if (value == null) return;
            setState(() => _selectedVisitType = value);
            _prefillHistoryForFollowUp();
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _chiefComplaintController,
          decoration: const InputDecoration(
            labelText: 'Chief Complaint *',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.sentences,
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Chief complaint is required.';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _historyController,
          decoration: InputDecoration(
            labelText: 'History of Present Illness',
            border: const OutlineInputBorder(),
            suffixIcon: _isPrefillingHistory
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : null,
          ),
          textCapitalization: TextCapitalization.sentences,
          maxLines: 3,
          onChanged: (_) {
            if (_historyAutoFilled) {
              setState(() => _historyAutoFilled = false);
            }
          },
        ),
        if (_historyAutoFilled) ...[
          const SizedBox(height: 6),
          Text(
            'Auto-filled from previous visit history.',
            style: TextStyle(
              fontSize: 12,
              color: Colors.teal.shade700,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
        const SizedBox(height: 16),
        TextFormField(
          controller: _physicalExamController,
          decoration: const InputDecoration(
            labelText: 'Physical Exam',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.sentences,
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _primaryDiagnosisController,
          decoration: const InputDecoration(
            labelText: 'Primary Diagnosis',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.words,
        ),
        CheckboxListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Add primary diagnosis to Problem List'),
          subtitle: const Text(
            'Optional quick-add. Duplicate active diagnosis will be skipped.',
          ),
          value: _quickAddPrimaryProblem,
          onChanged: (value) {
            setState(() => _quickAddPrimaryProblem = value ?? false);
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _notesController,
          decoration: const InputDecoration(
            labelText: 'Doctor Notes',
            border: OutlineInputBorder(),
          ),
          textCapitalization: TextCapitalization.sentences,
          maxLines: 3,
        ),
        const SizedBox(height: 16),
        _buildMedicationSection(),
        const SizedBox(height: 16),
        _buildFollowUpSection(),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Save as draft'),
          value: _saveAsDraft,
          onChanged: (value) => setState(() => _saveAsDraft = value),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveVisit,
            child: _isSaving
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(_saveAsDraft ? 'Save Draft' : 'Save Final Visit'),
          ),
        ),
      ],
    );
  }

  Widget _buildMedicationSection() {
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
                    'Medications',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                IconButton(
                  onPressed: _addMedicationRow,
                  tooltip: 'Add medication row',
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ...List.generate(_medications.length, (index) {
              final item = _medications[index];
              return Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Medication ${index + 1}',
                            style: const TextStyle(fontWeight: FontWeight.w500),
                          ),
                        ),
                        IconButton(
                          onPressed: () => _removeMedicationRow(index),
                          icon: const Icon(Icons.remove_circle_outline),
                          tooltip: 'Remove medication row',
                        ),
                      ],
                    ),
                    TextField(
                      controller: item.nameController,
                      decoration: const InputDecoration(
                        labelText: 'Medication Name',
                        border: OutlineInputBorder(),
                      ),
                      textCapitalization: TextCapitalization.words,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: item.dosageController,
                            decoration: const InputDecoration(
                              labelText: 'Dosage',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: item.frequencyController,
                            decoration: const InputDecoration(
                              labelText: 'Frequency',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: item.durationController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Duration (days)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: item.instructionsController,
                      decoration: const InputDecoration(
                        labelText: 'Instructions',
                        border: OutlineInputBorder(),
                      ),
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                  ],
                ),
              );
            }),
            Text(
              'Leave medication rows empty if no prescription is needed.',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFollowUpSection() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Follow-up Plan',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _selectFollowUpDate,
                    icon: const Icon(Icons.calendar_today),
                    label: Text(
                      _followUpDate == null
                          ? 'Set Follow-up Date'
                          : _formatDate(_followUpDate!),
                    ),
                  ),
                ),
                if (_followUpDate != null) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: () => setState(() => _followUpDate = null),
                    icon: const Icon(Icons.clear),
                    tooltip: 'Clear follow-up date',
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _followUpReasonController,
              decoration: const InputDecoration(
                labelText: 'Follow-up Reason',
                border: OutlineInputBorder(),
              ),
              textCapitalization: TextCapitalization.sentences,
              maxLines: 2,
            ),
          ],
        ),
      ),
    );
  }
}

class _MedicationDraft {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController dosageController = TextEditingController();
  final TextEditingController frequencyController = TextEditingController();
  final TextEditingController durationController = TextEditingController();
  final TextEditingController instructionsController = TextEditingController();

  void clear() {
    nameController.clear();
    dosageController.clear();
    frequencyController.clear();
    durationController.clear();
    instructionsController.clear();
  }

  void dispose() {
    nameController.dispose();
    dosageController.dispose();
    frequencyController.dispose();
    durationController.dispose();
    instructionsController.dispose();
  }
}

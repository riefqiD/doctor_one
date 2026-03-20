import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/patient.dart';
import '../../services/patient_service.dart';
import 'patient_timeline_screen.dart';

class PatientListScreen extends StatefulWidget {
  const PatientListScreen({super.key});

  @override
  State<PatientListScreen> createState() => _PatientListScreenState();
}

class _PatientListScreenState extends State<PatientListScreen> {
  static const int _pageSize = 20;

  final PatientService _patientService = PatientService();
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<Patient> _patients = [];

  Timer? _debounce;
  bool _isInitialLoading = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _offset = 0;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitialPatients();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadInitialPatients() async {
    if (!mounted) return;
    setState(() {
      _isInitialLoading = true;
      _offset = 0;
      _hasMore = true;
      _patients.clear();
    });

    try {
      final data = await _fetchPage(offset: 0);
      if (!mounted) return;
      setState(() {
        _patients.addAll(data);
        _offset = data.length;
        _hasMore = data.length == _pageSize;
      });
    } catch (error) {
      _showError('Failed to load patients: $error');
    } finally {
      if (mounted) setState(() => _isInitialLoading = false);
    }
  }

  Future<List<Patient>> _fetchPage({required int offset}) {
    if (_query.isEmpty) {
      return _patientService.getPatientsPage(limit: _pageSize, offset: offset);
    }

    return _patientService.searchPatients(
      _query,
      limit: _pageSize,
      offset: offset,
    );
  }

  Future<void> _loadMorePatients() async {
    if (_isLoadingMore || !_hasMore) return;

    setState(() => _isLoadingMore = true);
    try {
      final data = await _fetchPage(offset: _offset);
      if (!mounted) return;
      setState(() {
        _patients.addAll(data);
        _offset += data.length;
        _hasMore = data.length == _pageSize;
      });
    } catch (error) {
      _showError('Failed to load more patients: $error');
    } finally {
      if (mounted) setState(() => _isLoadingMore = false);
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 120) {
      _loadMorePatients();
    }
  }

  void _onSearchChanged(String value) {
    if (_debounce?.isActive ?? false) {
      _debounce?.cancel();
    }

    _debounce = Timer(const Duration(milliseconds: 400), () {
      final nextQuery = value.trim();
      if (_query == nextQuery) return;
      _query = nextQuery;
      _loadInitialPatients();
    });

    setState(() {});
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

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Patient List')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              controller: _searchController,
              onChanged: _onSearchChanged,
              decoration: InputDecoration(
                labelText: 'Search patient',
                hintText: 'NIK, full name, or phone',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        onPressed: () {
                          _searchController.clear();
                          _onSearchChanged('');
                        },
                        icon: const Icon(Icons.clear),
                      )
                    : null,
              ),
            ),
          ),
          Expanded(
            child: _isInitialLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadInitialPatients,
                    child: _patients.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: const [
                              Padding(
                                padding: EdgeInsets.all(24),
                                child: Center(
                                  child: Text('No patients found.'),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            controller: _scrollController,
                            physics: const AlwaysScrollableScrollPhysics(),
                            itemCount: _patients.length + (_isLoadingMore ? 1 : 0),
                            itemBuilder: (context, index) {
                              if (index >= _patients.length) {
                                return const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 16),
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                );
                              }

                              final patient = _patients[index];
                              final age = _calculateAge(patient.dob);

                              return Card(
                                margin: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                child: ListTile(
                                  title: Text(
                                    patient.fullName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  subtitle: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text('NIK: ${patient.nik}'),
                                      Text('${patient.gender}, $age yrs'),
                                    ],
                                  ),
                                  trailing: const Icon(Icons.chevron_right),
                                  isThreeLine: true,
                                  onTap: () async {
                                    await Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            PatientTimelineScreen(patient: patient),
                                      ),
                                    );
                                    _loadInitialPatients();
                                  },
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}

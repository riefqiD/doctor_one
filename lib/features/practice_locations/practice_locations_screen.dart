import 'package:flutter/material.dart';

import '../../models/practice_location.dart';
import '../../services/practice_location_service.dart';

class PracticeLocationsScreen extends StatefulWidget {
  const PracticeLocationsScreen({super.key});

  @override
  State<PracticeLocationsScreen> createState() =>
      _PracticeLocationsScreenState();
}

class _PracticeLocationsScreenState extends State<PracticeLocationsScreen> {
  final PracticeLocationService _locationService = PracticeLocationService();

  List<PracticeLocation> _locations = [];
  bool _isLoading = true;

  static const List<String> _locationTypes = [
    'hospital',
    'clinic',
    'private_practice',
    'teleconsultation',
  ];

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  Future<void> _loadLocations() async {
    setState(() => _isLoading = true);
    try {
      final locations = await _locationService.getLocations();
      if (!mounted) return;
      setState(() {
        _locations = locations;
      });
    } catch (error) {
      _showError(error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleActive(PracticeLocation location, bool value) async {
    try {
      await _locationService.setLocationActive(
        locationId: location.id,
        isActive: value,
      );
      if (!mounted) return;
      setState(() {
        _locations = _locations.map((item) {
          if (item.id == location.id) {
            return PracticeLocation(
              id: item.id,
              name: item.name,
              type: item.type,
              address: item.address,
              isActive: value,
              createdAt: item.createdAt,
            );
          }
          return item;
        }).toList();
      });
    } catch (error) {
      _showError(error.toString());
    }
  }

  Future<void> _showAddLocationDialog() async {
    final nameController = TextEditingController();
    final addressController = TextEditingController();
    var selectedType = _locationTypes.first;
    var isActive = true;
    var isSaving = false;

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Add Practice Location'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextField(
                      controller: nameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Location Name *',
                      ),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      initialValue: selectedType,
                      decoration: const InputDecoration(labelText: 'Type'),
                      items: _locationTypes
                          .map(
                            (type) => DropdownMenuItem(
                              value: type,
                              child: Text(_formatType(type)),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        setDialogState(() => selectedType = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: addressController,
                      maxLines: 2,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(labelText: 'Address'),
                    ),
                    const SizedBox(height: 12),
                    SwitchListTile.adaptive(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Active'),
                      value: isActive,
                      onChanged: (value) {
                        setDialogState(() => isActive = value);
                      },
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.of(context).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final name = nameController.text.trim();
                          if (name.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Location name is required.'),
                                backgroundColor: Colors.red,
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSaving = true);
                          try {
                            await _locationService.addLocation(
                              name: name,
                              type: selectedType,
                              address: addressController.text,
                              isActive: isActive,
                            );
                            if (!context.mounted) return;
                            Navigator.of(context).pop(true);
                          } catch (error) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(error.toString()),
                                backgroundColor: Colors.red,
                              ),
                            );
                            setDialogState(() => isSaving = false);
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    nameController.dispose();
    addressController.dispose();

    if (saved == true) {
      _loadLocations();
    }
  }

  String _formatType(String type) {
    return type
        .split('_')
        .map(
          (word) => word.isEmpty
              ? word
              : '${word[0].toUpperCase()}${word.substring(1)}',
        )
        .join(' ');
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
      appBar: AppBar(title: const Text('Practice Locations')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _locations.isEmpty
          ? const Center(
              child: Text('No practice location yet. Tap + to add one.'),
            )
          : ListView.builder(
              itemCount: _locations.length,
              itemBuilder: (context, index) {
                final location = _locations[index];
                return Card(
                  margin: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: ListTile(
                    title: Text(
                      location.name,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(_formatType(location.type)),
                        if ((location.address ?? '').trim().isNotEmpty)
                          Text(location.address!.trim()),
                      ],
                    ),
                    isThreeLine: (location.address ?? '').trim().isNotEmpty,
                    trailing: Switch(
                      value: location.isActive,
                      onChanged: (value) => _toggleActive(location, value),
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: _showAddLocationDialog,
        tooltip: 'Add Practice Location',
        child: const Icon(Icons.add_business),
      ),
    );
  }
}

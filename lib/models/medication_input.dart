class MedicationInput {
  final String medicationName;
  final String dosage;
  final String frequency;
  final int? durationDays;
  final String? instructions;

  MedicationInput({
    required this.medicationName,
    required this.dosage,
    required this.frequency,
    this.durationDays,
    this.instructions,
  });
}

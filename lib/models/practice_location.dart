class PracticeLocation {
  final String id;
  final String name;
  final String type;
  final String? address;
  final bool isActive;
  final DateTime? createdAt;

  PracticeLocation({
    required this.id,
    required this.name,
    required this.type,
    this.address,
    required this.isActive,
    this.createdAt,
  });

  factory PracticeLocation.fromJson(Map<String, dynamic> json) {
    return PracticeLocation(
      id: json['id'] as String,
      name: (json['name'] as String?)?.trim() ?? '',
      type: (json['type'] as String?)?.trim() ?? '',
      address: json['address'] as String?,
      isActive: json['is_active'] == true,
      createdAt: json['created_at'] == null
          ? null
          : DateTime.parse(json['created_at'] as String),
    );
  }
}

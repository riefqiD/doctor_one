class Patient {
  final String id;
  final String nik;
  final String fullName;
  final DateTime dob;
  final String gender;
  final String? phone;
  final String? address;
  final DateTime createdAt;
  final DateTime updatedAt;

  Patient({
    required this.id,
    required this.nik,
    required this.fullName,
    required this.dob,
    required this.gender,
    this.phone,
    this.address,
    required this.createdAt,
    required this.updatedAt,
  });

  factory Patient.fromJson(Map<String, dynamic> json) {
    return Patient(
      id: json['id'],
      nik: json['nik'],
      fullName: json['full_name'],
      dob: DateTime.parse(json['dob']),
      gender: json['gender'],
      phone: json['phone'] as String?,
      address: json['address'] as String?,
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      if (id.isNotEmpty) 'id': id,
      'nik': nik,
      'full_name': fullName,
      'dob':
          "${dob.year.toString().padLeft(4, '0')}-${dob.month.toString().padLeft(2, '0')}-${dob.day.toString().padLeft(2, '0')}",
      'gender': gender,
      if (phone != null) 'phone': phone,
      if (address != null) 'address': address,
    };
  }
}

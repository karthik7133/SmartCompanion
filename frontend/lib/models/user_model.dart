class UserModel {
  final String id;
  final String firebaseUid;
  final String role;
  final String name;
  final String phone;
  final List<String>? linkedFamily;
  final String? linkedElder;

  UserModel({
    required this.id,
    required this.firebaseUid,
    required this.role,
    required this.name,
    required this.phone,
    this.linkedFamily,
    this.linkedElder,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['_id'] ?? '',
      firebaseUid: json['firebaseUid'] ?? '',
      role: json['role'] ?? '',
      name: json['name'] ?? '',
      phone: json['phone'] ?? '',
      linkedFamily: json['linkedFamily'] != null ? List<String>.from(json['linkedFamily']) : null,
      linkedElder: json['linkedElder'] is Map ? json['linkedElder']['_id'].toString() : json['linkedElder']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'firebaseUid': firebaseUid,
      'role': role,
      'name': name,
      'phone': phone,
    };
  }
}

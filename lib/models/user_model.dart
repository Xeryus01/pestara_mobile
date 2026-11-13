// lib/models/user_model.dart

class UserModel {
  final int id;
  final String name;
  final String username;
  final String role;
  final String? noHp;
  final String? wilayah;

  UserModel({
    required this.id,
    required this.name,
    required this.username,
    required this.role,
    this.noHp,
    this.wilayah,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id:       json['id'],
      name:     json['name'],
      username: json['username'],
      role:     json['role'],
      noHp:     json['no_hp'],
      wilayah:  json['wilayah'],
    );
  }
}

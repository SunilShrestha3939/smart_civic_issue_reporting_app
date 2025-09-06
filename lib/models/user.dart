// lib/models/user.dart

class User {
  final int id;
  final String username;
  final String email;
  final bool isStaff; 

  final bool isAuthority;
  final String? role;

  User({
    required this.id,
    required this.username,
    required this.email,
    required this.isStaff,

    this.isAuthority = false, // Default to false
    this.role,
  });

  // Factory constructor to create a User from a JSON map
  factory User.fromJson(Map<String, dynamic> json) {
    return User(
      id: json['id'] as int,
      username: json['name'] as String? ?? '', 
      email: json['email'] as String? ?? '',
      isStaff: json['is_staff'] as bool? ?? false,

      isAuthority: json['is_authority'] as bool? ?? false, // New field
      role: json['role'] as String?,
    );
  }

  // Method to convert User to JSON map (less common for client-side)
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': username,
      'email': email,
      'is_staff': isStaff,

      'is_authority': isAuthority,
      'role': role,
    };
  }
}
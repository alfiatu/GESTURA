/// Peran pengguna di Gestura.
enum UserRole { guest, member, admin }

extension UserRoleX on UserRole {
  /// Label yang ditampilkan di UI.
  String get label => switch (this) {
    UserRole.guest => 'Tamu',
    UserRole.member => 'Member',
    UserRole.admin => 'Admin',
  };

  /// Nilai yang disimpan di backend (Firestore) nanti.
  String get id => name;
}

/// Pengguna yang sedang aktif di aplikasi.
///
/// `guest` adalah pengguna default tanpa akun: bisa memakai penerjemah dan
/// kamus, tetapi riwayatnya tidak disimpan permanen.
class AuthUser {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
  });

  final String id;
  final String name;
  final String email;
  final UserRole role;

  static const guest = AuthUser(
    id: 'guest',
    name: 'Tamu',
    email: '',
    role: UserRole.guest,
  );

  bool get isGuest => role == UserRole.guest;
  bool get isMember => role == UserRole.member;
  bool get isAdmin => role == UserRole.admin;

  /// Inisial untuk avatar.
  String get initials {
    final source = name.trim().isEmpty ? 'T' : name.trim();
    final parts = source.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  AuthUser copyWith({String? name, String? email, UserRole? role}) {
    return AuthUser(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
    );
  }
}

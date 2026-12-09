import 'package:flutter/foundation.dart';

import 'auth_user.dart';

/// Kesalahan autentikasi yang aman ditampilkan ke pengguna.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Kontrak autentikasi aplikasi.
///
/// Implementasi awal: [LocalAuthRepository] (in-memory, khusus pengembangan).
/// Implementasi produksi: `FirebaseAuthRepository` (Langkah 4) yang memakai
/// Firebase Auth + Firestore untuk menyimpan peran pengguna.
abstract class AuthRepository extends ChangeNotifier {
  AuthUser get currentUser;

  bool get isSignedIn => !currentUser.isGuest;

  Future<AuthUser> signIn({required String email, required String password});

  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  });

  /// Memperbarui nama tampilan pengguna yang sedang masuk.
  Future<AuthUser> updateProfileName(String name);

  /// Mengirim tautan atur ulang kata sandi ke [email].
  Future<void> sendPasswordReset(String email);

  Future<void> signOut();
}

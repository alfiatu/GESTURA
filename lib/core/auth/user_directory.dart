import 'auth_user.dart';

/// Kemampuan mengelola daftar pengguna, khusus untuk panel admin.
///
/// Sengaja dipisah dari [AuthRepository] supaya kontrak autentikasi tetap
/// sekecil mungkin. Implementasi lokal memenuhinya sekarang; nanti
/// `FirebaseAuthRepository` bisa memenuhinya lewat Firestore tanpa mengubah
/// layar admin. Layar memeriksa dukungan ini dengan `authRepository is
/// UserDirectory`, jadi backend yang belum mendukungnya tetap aman.
abstract class UserDirectory {
  /// Semua pengguna terdaftar, admin lebih dulu.
  List<AuthUser> get users;

  /// `true` bila [removeUser] benar-benar menghapus akun.
  ///
  /// Firebase Auth tidak mengizinkan client menghapus akun pengguna lain,
  /// sehingga implementasi Firebase hanya menonaktifkan profil.
  bool get supportsPermanentDeletion;

  /// Mengubah peran [userId].
  ///
  /// Melempar `AuthException` bila pengguna tidak ada atau perubahan akan
  /// menghilangkan admin terakhir.
  Future<void> updateRole(String userId, UserRole role);

  /// Menghapus akun [userId].
  ///
  /// Melempar `AuthException` bila akun sedang dipakai atau merupakan admin
  /// terakhir.
  Future<void> removeUser(String userId);
}

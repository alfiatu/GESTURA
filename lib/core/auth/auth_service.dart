import 'auth_repository.dart';
import 'local_auth_repository.dart';

/// Titik akses tunggal ke autentikasi.
///
/// Saat Firebase dipasang pada Langkah 4, cukup ganti satu baris di sini:
/// `FirebaseAuthRepository()` menggantikan `LocalAuthRepository.instance`.
/// Seluruh layar tidak perlu diubah.
final AuthRepository authRepository = LocalAuthRepository.instance;

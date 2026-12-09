import 'package:flutter/foundation.dart';

import '../firebase/firebase_bootstrap.dart';
import 'auth_repository.dart';
import 'firebase_auth_repository.dart';
import 'local_auth_repository.dart';

/// Titik akses tunggal ke autentikasi.
///
/// Android memakai Firebase setelah [initializeAuthRepository] berhasil.
/// Windows, widget test, dan kondisi tanpa konfigurasi tetap memakai
/// [LocalAuthRepository] supaya UI bisa dijalankan tanpa jaringan.
AuthRepository _repository = LocalAuthRepository.instance;

AuthRepository get authRepository => _repository;

/// Menyiapkan backend autentikasi sesuai platform.
///
/// Dipanggil sekali dari `main()` sebelum aplikasi dijalankan.
Future<void> initializeAuthRepository() async {
  if (!FirebaseBootstrap.isReady) {
    _repository = LocalAuthRepository.instance;
    return;
  }

  final firebase = FirebaseAuthRepository();
  try {
    await firebase.initialize();
    _repository = firebase;
  } catch (error, stack) {
    debugPrint('Firebase Auth gagal disiapkan, memakai mode lokal: $error');
    debugPrintStack(stackTrace: stack);
    _repository = LocalAuthRepository.instance;
  }
}

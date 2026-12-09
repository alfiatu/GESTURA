import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Inisialisasi Firebase hanya pada Android.
///
/// Build Windows dipakai untuk pratinjau antarmuka dan widget test berjalan
/// tanpa jaringan, jadi keduanya memakai implementasi lokal. Plugin Firebase
/// resmi tidak tersedia untuk Windows.
class FirebaseBootstrap {
  const FirebaseBootstrap._();

  static bool _ready = false;

  /// `true` bila [initialize] berhasil dan Firebase siap dipakai.
  static bool get isReady => _ready;

  static Future<bool> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      _ready = false;
      return false;
    }

    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp();
      }
      _ready = true;
    } catch (error, stack) {
      _ready = false;
      debugPrint('Firebase gagal diinisialisasi: $error');
      debugPrintStack(stackTrace: stack);
    }
    return _ready;
  }
}

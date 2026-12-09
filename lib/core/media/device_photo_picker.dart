import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Layanan pemilih foto dari galeri HP Android (khusus Admin Kamus).
///
/// Mengembalikan string `data:image/jpeg;base64,...` terkompresi agar langsung
/// dapat disimpan di Firestore maupun mode lokal tanpa konfigurasi bucket
/// terpisah. Mengembalikan `null` jika pengguna membatalkan.
class DevicePhotoPicker {
  const DevicePhotoPicker._();

  static const MethodChannel _channel = MethodChannel('com.gestura.app/media');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<String?> pickCompressedPhoto() async {
    if (!isSupported) return null;
    final encoded = await _channel.invokeMethod<String>('pickImage');
    if (encoded == null || encoded.trim().isEmpty) return null;
    return encoded;
  }
}

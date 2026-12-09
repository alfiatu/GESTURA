import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Jembatan suara 2 arah bawaan Android:
/// - **Text-to-Speech (`speak`)**: membacakan hasil isyarat/teks teman Tuli
///   dengan suara bahasa Indonesia kepada lawan bicara.
/// - **Speech-to-Text (`listen`)**: mengubah suara lawan bicara menjadi teks
///   otomatis (untuk ditampilkan besar & diurai menjadi isyarat BISINDO).
class DeviceSpeechService {
  const DeviceSpeechService._();

  static const MethodChannel _channel = MethodChannel('com.gestura.app/speech');

  static bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> speak(String text) async {
    final clean = text.trim();
    if (!isSupported || clean.isEmpty) return false;
    final ok = await _channel.invokeMethod<bool>('speak', {'text': clean});
    return ok == true;
  }

  static Future<void> stopSpeaking() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('stopSpeaking');
    } catch (_) {}
  }

  /// Membuka mikrofon pengenal suara Android. Mengembalikan teks hasil ucap,
  /// atau `null` jika dibatalkan.
  static Future<String?> listen() async {
    if (!isSupported) return null;
    final text = await _channel.invokeMethod<String>('listen');
    final clean = text?.trim() ?? '';
    return clean.isEmpty ? null : clean;
  }
}

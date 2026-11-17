import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vision/hand_landmark_service.dart';

/// Satu tebakan huruf beserta seberapa yakin model lokal terhadapnya.
class SignPrediction {
  const SignPrediction({
    required this.label,
    required this.confidence,
    required this.distance,
  });

  /// Huruf hasil prediksi, misalnya `A`.
  final String label;

  /// Perkiraan keyakinan 0..99. Diturunkan dari jarak fitur, bukan
  /// probabilitas model terlatih, jadi jangan dibaca sebagai akurasi.
  final int confidence;

  /// Jarak rata-rata ke sampel terdekat. Lebih kecil berarti lebih mirip.
  final double distance;
}

/// Kontrak pengenal isyarat.
///
/// Implementasi saat ini hanya membandingkan fitur tangan dengan sampel yang
/// dikumpulkan pengguna di perangkat ([LocalSampleClassifier]). Ketika model
/// TFLite terlatih dipasang, kelas baru cukup mengimplementasikan antarmuka ini
/// dan layar kamera tidak perlu diubah.
abstract class SignClassifier {
  /// Memuat data yang dibutuhkan (sampel tersimpan) sebelum dipakai.
  Future<void> load();

  /// Apakah sudah ada cukup data untuk memberi prediksi.
  bool get isReady;

  /// Menebak huruf dari 21 titik tangan, atau `null` bila belum yakin.
  SignPrediction? classify(List<HandLandmark> landmarks);

  /// Menyimpan satu contoh untuk [label].
  Future<void> addSample(String label, List<HandLandmark> landmarks);

  /// Menghapus seluruh contoh yang tersimpan.
  Future<void> clearSamples();

  /// Jumlah contoh per huruf.
  Map<String, int> get sampleCounts;

  /// Total contoh yang tersimpan.
  int get totalSamples;
}

/// Mengubah 21 titik tangan menjadi 63 angka yang tidak bergantung posisi dan
/// jarak tangan ke kamera.
///
/// Titik nol dipindah ke pergelangan tangan dan skala diambil dari jarak
/// pergelangan ke pangkal jari tengah, sehingga isyarat yang sama tetap
/// menghasilkan fitur mirip walau tangan bergeser atau maju-mundur.
List<double> handFeatures(List<HandLandmark> landmarks) {
  if (landmarks.length != 21) {
    throw ArgumentError.value(
      landmarks.length,
      'landmarks',
      'Butuh tepat 21 titik tangan',
    );
  }
  final wrist = landmarks[0];
  final middleMcp = landmarks[9];
  final dx = middleMcp.x - wrist.x;
  final dy = middleMcp.y - wrist.y;
  final dz = middleMcp.z - wrist.z;
  final scale = math.max(0.0001, math.sqrt(dx * dx + dy * dy + dz * dz));

  final features = <double>[];
  for (final point in landmarks) {
    features
      ..add((point.x - wrist.x) / scale)
      ..add((point.y - wrist.y) / scale)
      ..add((point.z - wrist.z) / scale);
  }
  return features;
}

/// Pengenal baseline: sampel terdekat (nearest neighbour) di perangkat.
///
/// Ini **bukan** model BISINDO terlatih. MediaPipe hanya menyediakan titik
/// tangan; huruf baru bisa ditebak setelah pengguna mengumpulkan beberapa
/// contoh untuk huruf tersebut. Bila tidak ada sampel yang cukup dekat,
/// pengenal mengembalikan `null` daripada mengarang huruf.
class LocalSampleClassifier implements SignClassifier {
  LocalSampleClassifier({
    SharedPreferences? preferences,
    this.maxDistance = 0.22,
    this.confidenceScale = 0.35,
  }) {
    _preferences = preferences;
  }

  /// Batas jarak rata-rata agar sebuah sampel dianggap cocok.
  final double maxDistance;

  /// Pembagi untuk mengubah jarak menjadi perkiraan keyakinan.
  final double confidenceScale;

  static const _storageKey = 'gestura_alphabet_landmarks_v1';

  /// Kunci lama dari versi sebelum rebranding, dibaca sekali untuk migrasi.
  static const _legacyStorageKey = 'bisindo_alphabet_landmark_samples_v1';

  SharedPreferences? _preferences;
  Map<String, List<List<double>>> _samples = {};
  bool _loaded = false;

  @override
  bool get isReady => _samples.values.any((list) => list.isNotEmpty);

  @override
  Map<String, int> get sampleCounts =>
      _samples.map((label, samples) => MapEntry(label, samples.length));

  @override
  int get totalSamples =>
      _samples.values.fold(0, (sum, samples) => sum + samples.length);

  @override
  Future<void> load() async {
    if (_loaded) return;
    final prefs = _preferences ??= await SharedPreferences.getInstance();
    final raw =
        prefs.getString(_storageKey) ?? prefs.getString(_legacyStorageKey);
    if (raw != null) {
      try {
        _samples = _decode(raw);
      } catch (error) {
        // Data rusak tidak boleh membuat layar kamera gagal dibuka.
        debugPrint('Sampel huruf tidak bisa dibaca: $error');
        _samples = {};
      }
    }
    _loaded = true;
  }

  static Map<String, List<List<double>>> _decode(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Struktur sampel bukan objek');
    }
    return decoded.map((label, value) {
      if (value is! List) {
        throw FormatException('Sampel $label bukan daftar');
      }
      final rows = value.map((row) {
        if (row is! List) throw FormatException('Baris sampel $label rusak');
        return row.map((v) => (v as num).toDouble()).toList(growable: false);
      }).toList(growable: false);
      return MapEntry(label, rows);
    });
  }

  @override
  SignPrediction? classify(List<HandLandmark> landmarks) {
    if (!isReady || landmarks.length != 21) return null;
    final features = handFeatures(landmarks);

    String? bestLabel;
    var bestDistance = double.infinity;
    for (final entry in _samples.entries) {
      for (final sample in entry.value) {
        if (sample.length != features.length) continue;
        var sum = 0.0;
        for (var i = 0; i < features.length; i++) {
          final delta = features[i] - sample[i];
          sum += delta * delta;
        }
        final distance = math.sqrt(sum / features.length);
        if (distance < bestDistance) {
          bestDistance = distance;
          bestLabel = entry.key;
        }
      }
    }

    // Tolak kecocokan yang lemah daripada menampilkan huruf yang salah.
    if (bestLabel == null || bestDistance > maxDistance) return null;
    final confidence = (100 * (1 - bestDistance / confidenceScale))
        .clamp(0, 99)
        .round();
    return SignPrediction(
      label: bestLabel,
      confidence: confidence,
      distance: bestDistance,
    );
  }

  @override
  Future<void> addSample(String label, List<HandLandmark> landmarks) async {
    final features = handFeatures(landmarks);
    _samples.putIfAbsent(label, () => []).add(features);
    await _persist();
  }

  @override
  Future<void> clearSamples() async {
    _samples = {};
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = _preferences ??= await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_samples));
  }
}

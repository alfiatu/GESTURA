import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../vision/hand_landmark_service.dart';

/// Satu tebakan huruf/kata beserta seberapa yakin model lokal terhadapnya.
class SignPrediction {
  const SignPrediction({
    required this.label,
    required this.confidence,
    required this.distance,
    this.isMotion = false,
  });

  final String label;
  final int confidence;
  final double distance;
  final bool isMotion;
}

/// Kontrak pengenal isyarat pose diam (mendukung 1 tangan maupun 2 tangan).
abstract class SignClassifier {
  Future<void> load();

  bool get isReady;

  /// Menebak huruf/kata dari daftar tangan yang terdeteksi (1 atau 2 tangan).
  SignPrediction? classifyHands(List<List<HandLandmark>> hands);

  /// Pintasan untuk 1 tangan.
  SignPrediction? classify(List<HandLandmark> landmarks);

  /// Menyimpan satu contoh pose diam untuk [label] (1 atau 2 tangan).
  Future<void> addHandsSample(String label, List<List<HandLandmark>> hands);

  /// Pintasan untuk menyimpan contoh 1 tangan.
  Future<void> addSample(String label, List<HandLandmark> landmarks);

  Future<void> removeSamplesFor(String label);

  Future<void> clearSamples();

  Map<String, int> get sampleCounts;

  int get totalSamples;
}

double _palmScale(List<HandLandmark> landmarks) {
  final wrist = landmarks[0];
  final middleMcp = landmarks[9];
  final dx = middleMcp.x - wrist.x;
  final dy = middleMcp.y - wrist.y;
  final dz = middleMcp.z - wrist.z;
  return math.max(0.0001, math.sqrt(dx * dx + dy * dy + dz * dz));
}

({double cx, double cy, double cz, double scale}) _anchorForHands(
  List<List<HandLandmark>> sortedHands,
) {
  if (sortedHands.length == 1) {
    final w = sortedHands.first[0];
    return (cx: w.x, cy: w.y, cz: w.z, scale: _palmScale(sortedHands.first));
  }
  final w0 = sortedHands[0][0];
  final w1 = sortedHands[1][0];
  final scale = math.max(
    0.0001,
    (_palmScale(sortedHands[0]) + _palmScale(sortedHands[1])) / 2,
  );
  return (
    cx: (w0.x + w1.x) / 2,
    cy: (w0.y + w1.y) / 2,
    cz: (w0.z + w1.z) / 2,
    scale: scale,
  );
}

List<List<HandLandmark>> _sortHands(List<List<HandLandmark>> hands) {
  final pair = hands.take(2).toList(growable: false);
  for (final h in pair) {
    if (h.length != 21) {
      throw ArgumentError.value(h.length, 'hands', 'Butuh tepat 21 titik tangan');
    }
  }
  if (pair.length == 1) return pair;
  return [...pair]..sort((a, b) => a[0].x.compareTo(b[0].x));
}

/// Mengubah 21 titik satu tangan menjadi 63 angka ternormalisasi terhadap
/// pergelangan tangan dan ukuran telapak.
List<double> handFeatures(List<HandLandmark> landmarks) {
  if (landmarks.length != 21) {
    throw ArgumentError.value(
      landmarks.length,
      'landmarks',
      'Butuh tepat 21 titik tangan',
    );
  }
  final wrist = landmarks[0];
  final scale = _palmScale(landmarks);

  final features = <double>[];
  for (final point in landmarks) {
    features
      ..add((point.x - wrist.x) / scale)
      ..add((point.y - wrist.y) / scale)
      ..add((point.z - wrist.z) / scale);
  }
  return features;
}

/// Mengubah 1 atau 2 tangan menjadi vektor fitur 126 angka.
///
/// - Jika **1 tangan**: 63 angka pertama diisi fitur tangan tersebut, 63 angka
///   berikutnya bernilai `0` agar tidak tertukar dengan isyarat 2 tangan.
/// - Jika **2 tangan**: tangan diurutkan konsisten dari kiri ke kanan (berdasar
///   `wrist.x`), lalu dinormalisasi terhadap titik tengah dan skala telapak
///   rata-rata keduanya sehingga jarak dan posisi relatif antar-kedua tangan
///   ikut terjaga.
List<double> multiHandFeatures(List<List<HandLandmark>> hands) {
  if (hands.isEmpty) {
    throw ArgumentError.value(hands.length, 'hands', 'Minimal 1 tangan');
  }
  if (hands.length == 1) {
    return [...handFeatures(hands.first), ...List<double>.filled(63, 0.0)];
  }

  final sorted = _sortHands(hands);
  final anchor = _anchorForHands(sorted);

  final features = <double>[];
  for (final h in sorted) {
    for (final p in h) {
      features
        ..add((p.x - anchor.cx) / anchor.scale)
        ..add((p.y - anchor.cy) / anchor.scale)
        ..add((p.z - anchor.cz) / anchor.scale);
    }
  }
  return features;
}

/// Mengukur seberapa jauh tangan/ujung jari bergerak dalam satu rangkaian frame,
/// ternormalisasi terhadap ukuran telapak tangan.
///
/// Nilai kecil (~`< 0.35`) menandakan pose diam (seperti `I`); nilai besar
/// menandakan isyarat bergerak (seperti `J`, `Z`, atau kata dinamis).
double clipMotionSpan(List<List<List<HandLandmark>>> frames) {
  final valid = [
    for (final f in frames)
      if (f.isNotEmpty && f.every((h) => h.length == 21)) _sortHands(f),
  ];
  if (valid.length < 2) return 0;

  final anchor = _anchorForHands(valid.first);
  var maxSpan = 0.0;

  for (var handIdx = 0; handIdx < 2; handIdx++) {
    for (final lmIdx in const [0, 8, 20]) {
      var minX = double.infinity;
      var maxX = double.negativeInfinity;
      var minY = double.infinity;
      var maxY = double.negativeInfinity;
      var count = 0;

      for (final frame in valid) {
        if (handIdx >= frame.length) continue;
        final p = frame[handIdx][lmIdx];
        if (p.x < minX) minX = p.x;
        if (p.x > maxX) maxX = p.x;
        if (p.y < minY) minY = p.y;
        if (p.y > maxY) maxY = p.y;
        count++;
      }

      if (count >= 2) {
        final dx = (maxX - minX) / anchor.scale;
        final dy = (maxY - minY) / anchor.scale;
        final span = math.sqrt(dx * dx + dy * dy);
        if (span > maxSpan) maxSpan = span;
      }
    }
  }

  return maxSpan;
}

/// Mengekstrak urutan fitur tetap ([steps] langkah) yang menggabungkan bentuk
/// jari dan lintasan gerak ternormalisasi untuk klasifikasi isyarat dinamis.
({bool twoHand, List<List<double>> sequence}) extractMotionSequence(
  List<List<List<HandLandmark>>> frames, {
  int steps = 12,
}) {
  final valid = [
    for (final f in frames)
      if (f.isNotEmpty && f.every((h) => h.length == 21)) _sortHands(f),
  ];
  if (valid.length < 4) {
    throw ArgumentError.value(
      valid.length,
      'frames',
      'Butuh minimal 4 frame tangan untuk merekam gerakan',
    );
  }

  final twoHandFrames = valid.where((f) => f.length >= 2).length;
  final isTwoHand = twoHandFrames * 2 >= valid.length;
  final firstAnchorFrame = isTwoHand
      ? valid.firstWhere((f) => f.length >= 2, orElse: () => valid.first)
      : valid.first;
  final anchor = _anchorForHands(firstAnchorFrame);

  final sequence = <List<double>>[];
  List<List<HandLandmark>>? lastTwoHandFrame;

  for (var t = 0; t < steps; t++) {
    final index = ((t * (valid.length - 1)) / (steps - 1)).round();
    var frame = valid[index];
    if (isTwoHand) {
      if (frame.length >= 2) {
        lastTwoHandFrame = frame;
      } else if (lastTwoHandFrame != null) {
        frame = lastTwoHandFrame;
      } else {
        frame = [frame.first, frame.first];
      }
    } else if (frame.length > 1) {
      frame = [frame.first];
    }

    final shape = isTwoHand
        ? multiHandFeatures(frame)
        : handFeatures(frame.first);

    // Tambah lintasan titik utama (pergelangan, telunjuk, kelingking) relatif
    // terhadap posisi awal klip agar gerakan seperti putaran `J` terbaca jelas.
    final trajectory = <double>[];
    for (final hand in frame) {
      for (final idx in const [0, 8, 20]) {
        final p = hand[idx];
        trajectory
          ..add(((p.x - anchor.cx) / anchor.scale) * 1.4)
          ..add(((p.y - anchor.cy) / anchor.scale) * 1.4);
      }
    }
    sequence.add([...shape, ...trajectory]);
  }

  return (twoHand: isTwoHand, sequence: sequence);
}

/// Pengenal sampel pose diam terdekat di perangkat (mendukung 1 & 2 tangan).
class LocalSampleClassifier implements SignClassifier {
  LocalSampleClassifier({
    SharedPreferences? preferences,
    this.maxDistance = 0.28,
    this.confidenceScale = 0.42,
  }) {
    _preferences = preferences;
  }

  final double maxDistance;
  final double confidenceScale;

  static const _storageKey = 'gestura_alphabet_landmarks_v2';
  static const _legacyV1Key = 'gestura_alphabet_landmarks_v1';
  static const _legacyBisindoKey = 'bisindo_alphabet_landmark_samples_v1';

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
        prefs.getString(_storageKey) ??
        prefs.getString(_legacyV1Key) ??
        prefs.getString(_legacyBisindoKey);
    if (raw != null) {
      try {
        _samples = _decode(raw);
      } catch (error) {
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
        final nums = row.map((v) => (v as num).toDouble()).toList();
        if (nums.length == 63) {
          return [...nums, ...List<double>.filled(63, 0.0)];
        }
        return nums;
      }).toList();
      return MapEntry(label, rows);
    });
  }

  @override
  SignPrediction? classify(List<HandLandmark> landmarks) =>
      landmarks.length == 21 ? classifyHands([landmarks]) : null;

  @override
  SignPrediction? classifyHands(List<List<HandLandmark>> hands) {
    if (!isReady || hands.isEmpty) return null;
    for (final h in hands) {
      if (h.length != 21) return null;
    }

    final isTwoHandInput = hands.length >= 2;
    final features = multiHandFeatures(hands);

    String? bestLabel;
    var bestDistance = double.infinity;
    for (final entry in _samples.entries) {
      for (final sample in entry.value) {
        if (sample.length != features.length) continue;
        final sampleIsTwoHand = sample.skip(63).any((v) => v != 0.0);
        if (sampleIsTwoHand != isTwoHandInput) continue;

        final compareLength = isTwoHandInput ? 126 : 63;
        var sum = 0.0;
        for (var i = 0; i < compareLength; i++) {
          final delta = features[i] - sample[i];
          sum += delta * delta;
        }
        final distance = math.sqrt(sum / compareLength);
        if (distance < bestDistance) {
          bestDistance = distance;
          bestLabel = entry.key;
        }
      }
    }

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
  Future<void> addSample(String label, List<HandLandmark> landmarks) =>
      addHandsSample(label, [landmarks]);

  @override
  Future<void> addHandsSample(
    String label,
    List<List<HandLandmark>> hands,
  ) async {
    final features = multiHandFeatures(hands);
    _samples.putIfAbsent(label, () => []).add(features);
    await _persist();
  }

  @override
  Future<void> removeSamplesFor(String label) async {
    if (_samples.remove(label) == null) return;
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

class _MotionSample {
  const _MotionSample({required this.twoHand, required this.sequence});

  final bool twoHand;
  final List<List<double>> sequence;

  Map<String, dynamic> toJson() => {
    'twoHand': twoHand,
    'sequence': sequence,
  };

  factory _MotionSample.fromJson(Map<String, dynamic> json) {
    final twoHand = json['twoHand'] == true;
    final rawSeq = json['sequence'] as List<dynamic>;
    final seq = rawSeq
        .map(
          (row) => (row as List<dynamic>)
              .map((v) => (v as num).toDouble())
              .toList(growable: false),
        )
        .toList(growable: false);
    return _MotionSample(twoHand: twoHand, sequence: seq);
  }
}

/// Pengenal isyarat **bergerak** di perangkat (huruf dinamis seperti `J`/`Z`
/// maupun kata apa pun) menggunakan *Dynamic Time Warping* (DTW) berband.
class MotionSampleClassifier {
  MotionSampleClassifier({
    SharedPreferences? preferences,
    this.maxDistance = 0.48,
    this.confidenceScale = 0.72,
    this.steps = 12,
  }) {
    _preferences = preferences;
  }

  final double maxDistance;
  final double confidenceScale;
  final int steps;

  static const _storageKey = 'gestura_motion_gestures_v1';

  SharedPreferences? _preferences;
  Map<String, List<_MotionSample>> _samples = {};
  bool _loaded = false;

  bool get isReady => _samples.values.any((list) => list.isNotEmpty);

  Map<String, int> get sampleCounts =>
      _samples.map((label, samples) => MapEntry(label, samples.length));

  int get totalSamples =>
      _samples.values.fold(0, (sum, samples) => sum + samples.length);

  Future<void> load() async {
    if (_loaded) return;
    final prefs = _preferences ??= await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map<String, dynamic>) {
          _samples = decoded.map((label, value) {
            final rows = (value as List<dynamic>)
                .map(
                  (item) =>
                      _MotionSample.fromJson(item as Map<String, dynamic>),
                )
                .toList();
            return MapEntry(label, rows);
          });
        }
      } catch (error) {
        debugPrint('Sampel gerak tidak bisa dibaca: $error');
        _samples = {};
      }
    }
    _loaded = true;
  }

  Future<void> addMotionSample(
    String label,
    List<List<List<HandLandmark>>> frames,
  ) async {
    final extracted = extractMotionSequence(frames, steps: steps);
    _samples
        .putIfAbsent(label, () => [])
        .add(
          _MotionSample(
            twoHand: extracted.twoHand,
            sequence: extracted.sequence,
          ),
        );
    await _persist();
  }

  SignPrediction? classifyMotion(List<List<List<HandLandmark>>> frames) {
    if (!isReady || frames.length < 4) return null;

    final ({bool twoHand, List<List<double>> sequence}) extracted;
    try {
      extracted = extractMotionSequence(frames, steps: steps);
    } catch (_) {
      return null;
    }

    String? bestLabel;
    var bestDistance = double.infinity;

    for (final entry in _samples.entries) {
      for (final sample in entry.value) {
        if (sample.twoHand != extracted.twoHand) continue;
        if (sample.sequence.length != extracted.sequence.length) continue;

        final distance = _dtwDistance(extracted.sequence, sample.sequence);
        if (distance < bestDistance) {
          bestDistance = distance;
          bestLabel = entry.key;
        }
      }
    }

    if (bestLabel == null || bestDistance > maxDistance) return null;
    final confidence = (100 * (1 - bestDistance / confidenceScale))
        .clamp(0, 99)
        .round();
    return SignPrediction(
      label: bestLabel,
      confidence: confidence,
      distance: bestDistance,
      isMotion: true,
    );
  }

  static double _dtwDistance(List<List<double>> a, List<List<double>> b) {
    final n = a.length;
    const band = 2;
    const inf = 1e9;
    final dp = List.generate(n, (_) => List<double>.filled(n, inf));

    double stepCost(int i, int j) {
      final va = a[i];
      final vb = b[j];
      var sum = 0.0;
      for (var k = 0; k < va.length; k++) {
        final d = va[k] - vb[k];
        sum += d * d;
      }
      return math.sqrt(sum / va.length);
    }

    dp[0][0] = stepCost(0, 0);
    for (var i = 0; i < n; i++) {
      final jStart = math.max(0, i - band);
      final jEnd = math.min(n - 1, i + band);
      for (var j = jStart; j <= jEnd; j++) {
        if (i == 0 && j == 0) continue;
        var prev = inf;
        if (i > 0 && dp[i - 1][j] < prev) prev = dp[i - 1][j];
        if (j > 0 && dp[i][j - 1] < prev) prev = dp[i][j - 1];
        if (i > 0 && j > 0 && dp[i - 1][j - 1] < prev) prev = dp[i - 1][j - 1];
        dp[i][j] = stepCost(i, j) + prev;
      }
    }
    return dp[n - 1][n - 1] / n;
  }

  Future<void> removeSamplesFor(String label) async {
    if (_samples.remove(label) == null) return;
    await _persist();
  }

  Future<void> clearSamples() async {
    _samples = {};
    await _persist();
  }

  Future<void> _persist() async {
    final prefs = _preferences ??= await SharedPreferences.getInstance();
    final encoded = _samples.map(
      (label, list) =>
          MapEntry(label, list.map((s) => s.toJson()).toList(growable: false)),
    );
    await prefs.setString(_storageKey, jsonEncode(encoded));
  }
}

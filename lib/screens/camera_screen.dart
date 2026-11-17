import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:mediapipeline_flutter/mediapipeline_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/app_config.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';

/// Real-time hand landmark detection + user-trained nearest-neighbour alphabet.
/// Important: MediaPipe detects landmarks; it does NOT ship a BISINDO/A-Z model.
/// Users must collect samples for each letter before that letter can be predicted.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _camera;
  CameraDescription? _selectedCamera;
  bool _initializing = true;
  bool _processing = false;
  bool _modelReady = false;
  String? _error;
  String _selectedLetter = 'A';
  String? _prediction;
  double? _distance;
  List<double>? _latestFeatures;
  DateTime _lastProcessed = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastHistoryAt = DateTime.fromMillisecondsSinceEpoch(0);
  Map<String, List<List<double>>> _samples = {};
  static const _storageKey = 'bisindo_alphabet_landmark_samples_v1';
  static final List<String> _letters = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_storageKey);
      if (saved != null) {
        final decoded = jsonDecode(saved) as Map<String, dynamic>;
        _samples = decoded.map(
          (key, value) => MapEntry(
            key,
            (value as List)
                .map(
                  (row) =>
                      (row as List).map((v) => (v as num).toDouble()).toList(),
                )
                .toList(),
          ),
        );
      }
      await MediapipelineFlutter.initializeHandLandmarker(
        maxHands: 1,
        minHandDetectionConfidence: 0.55,
        minHandPresenceConfidence: 0.55,
        minTrackingConfidence: 0.55,
      );
      _modelReady = true;
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('Kamera tidak ditemukan pada perangkat ini.');
      }
      _selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      await _openCamera(_selectedCamera!);
      if (mounted) {
        setState(() => _initializing = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Gagal membuka kamera/AI: $e';
          _initializing = false;
        });
      }
    }
  }

  Future<void> _openCamera(CameraDescription description) async {
    final old = _camera;
    if (old != null) {
      if (old.value.isStreamingImages) await old.stopImageStream();
      await old.dispose();
    }
    final controller = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    _camera = controller;
    await controller.initialize();
    if (!mounted) return;
    await controller.startImageStream(_onFrame);
    setState(() {});
  }

  Future<void> _onFrame(CameraImage image) async {
    final camera = _camera;
    if (!_modelReady || camera == null || _processing || !mounted) return;
    final now = DateTime.now();
    if (now.difference(_lastProcessed).inMilliseconds < 180) return;
    _lastProcessed = now;
    _processing = true;
    try {
      final result = await MediapipelineFlutter.detectCameraImage(
        image: image,
        rotationDegrees: camera.description.sensorOrientation,
      );
      if (!mounted) return;
      if (!result.hasHand || result.hands.isEmpty) {
        setState(() {
          _latestFeatures = null;
          _prediction = null;
          _distance = null;
        });
        return;
      }
      final hand = result.hands.first;
      if (hand.landmarks.length != 21) return;
      final features = _normalizeLandmarks(
        hand.landmarks.map((p) => [p.x, p.y, p.z]).toList(),
      );
      final match = _classify(features);
      setState(() {
        _latestFeatures = features;
        _prediction = match?.$1;
        _distance = match?.$2;
      });
      // Add history only when the same letter is currently predicted and enough time passed.
      if (match != null && now.difference(_lastHistoryAt).inSeconds >= 3) {
        _lastHistoryAt = now;
        final distance = match.$2;
        final estimatedSimilarity = (100 * (1 - distance / 0.35))
            .clamp(0, 99)
            .round();
        AppData.instance.addHistory(
          RecognitionResult(
            word: 'HURUF ${match.$1}',
            confidence: estimatedSimilarity,
            alternatives: const [],
            time: now,
          ),
        );
      }
    } catch (e) {
      debugPrint('Hand landmark error: $e');
    } finally {
      _processing = false;
    }
  }

  /// Normalize coordinates relative to wrist and palm scale, reducing sensitivity
  /// to hand position and distance from camera. Returns 63 values (21 x 3).
  List<double> _normalizeLandmarks(List<List<double>> points) {
    final wrist = points[0];
    final middleMcp = points[9];
    final dx = middleMcp[0] - wrist[0];
    final dy = middleMcp[1] - wrist[1];
    final dz = middleMcp[2] - wrist[2];
    final scale = math.max(0.0001, math.sqrt(dx * dx + dy * dy + dz * dz));
    return points
        .expand(
          (p) => [
            (p[0] - wrist[0]) / scale,
            (p[1] - wrist[1]) / scale,
            (p[2] - wrist[2]) / scale,
          ],
        )
        .toList();
  }

  /// Nearest sample matching. This is a simple on-device baseline classifier,
  /// not a pretrained BISINDO model. Collect multiple samples per letter first.
  (String, double)? _classify(List<double> features) {
    String? bestLetter;
    double bestDistance = double.infinity;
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
          bestLetter = entry.key;
        }
      }
    }
    // Reject uncertain matches rather than inventing a letter.
    if (bestLetter == null || bestDistance > 0.22) return null;
    return (bestLetter, bestDistance);
  }

  Future<void> _saveSamples() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_samples));
  }

  Future<void> _addSample() async {
    final features = _latestFeatures;
    if (features == null) {
      _show('Belum ada tangan terdeteksi. Posisikan tangan di depan kamera.');
      return;
    }
    setState(() {
      _samples.putIfAbsent(_selectedLetter, () => []);
      _samples[_selectedLetter]!.add(features);
    });
    await _saveSamples();
    _show(
      'Sampel huruf $_selectedLetter tersimpan (${_samples[_selectedLetter]!.length} sampel).',
    );
  }

  Future<void> _clearSamples() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus data latihan?'),
        content: const Text(
          'Semua sampel abjad yang dikumpulkan di perangkat ini akan dihapus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      setState(() => _samples = {});
      await _saveSamples();
      _show('Data latihan dihapus.');
    }
  }

  Future<void> _switchCamera() async {
    final cameras = await availableCameras();
    if (cameras.length < 2) {
      _show('Perangkat hanya memiliki satu kamera.');
      return;
    }
    final current = _selectedCamera!;
    final next = cameras.firstWhere(
      (c) => c.lensDirection != current.lensDirection,
      orElse: () => cameras.first,
    );
    try {
      setState(() => _initializing = true);
      await _openCamera(next);
      _selectedCamera = next;
      if (mounted) {
        setState(() => _initializing = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = 'Tidak bisa mengganti kamera: $e';
          _initializing = false;
        });
      }
    }
  }

  void _show(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      camera.dispose();
      _camera = null;
    } else if (state == AppLifecycleState.resumed && _selectedCamera != null) {
      _openCamera(_selectedCamera!).catchError((e) {
        if (mounted) {
          setState(() => _error = 'Kamera gagal aktif kembali: $e');
        }
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final camera = _camera;
    if (camera != null) {
      if (camera.value.isStreamingImages) camera.stopImageStream();
      camera.dispose();
    }
    if (_modelReady) MediapipelineFlutter.closeHandLandmarker();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final totalSamples = _samples.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );
    return Scaffold(
      backgroundColor: AppColors.cameraBg,
      appBar: AppBar(
        backgroundColor: AppColors.cameraBg,
        title: const Text('Penerjemah Abjad Real-time'),
        actions: [
          IconButton(
            onPressed: _switchCamera,
            tooltip: 'Ganti kamera',
            icon: const Icon(Icons.cameraswitch),
          ),
        ],
      ),
      body: SafeArea(
        child: _initializing
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.orange),
              )
            : _error != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.circle,
                          color: Colors.greenAccent,
                          size: 10,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Kamera aktif · deteksi tangan MediaPipe',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        if (AppConfig.demoMode) ...[
                          Container(
                            margin: const EdgeInsets.only(right: 10),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Text(
                              'MODE DEMO',
                              style: TextStyle(
                                color: AppColors.tealDark,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ),
                        ],
                        Text(
                          '$totalSamples sampel',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            if (camera != null && camera.value.isInitialized)
                              CameraPreview(camera)
                            else
                              const ColoredBox(color: Colors.black),
                            IgnorePointer(
                              child: CustomPaint(painter: _CornerPainter()),
                            ),
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 12,
                              child: Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.72),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'PREDIKSI ABJAD',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 10,
                                        letterSpacing: 1.2,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _prediction ??
                                          (_latestFeatures == null
                                              ? 'Tangan belum terdeteksi'
                                              : 'Belum yakin'),
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 28,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (_distance != null)
                                      Text(
                                        'Jarak model: ${_distance!.toStringAsFixed(3)} · lebih kecil biasanya lebih mirip',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Latih huruf pada perangkat ini',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                initialValue: _selectedLetter,
                                dropdownColor: AppColors.cameraSurface,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                                decoration: const InputDecoration(
                                  labelText: 'Huruf sampel',
                                  filled: true,
                                  fillColor: Color(0xFF26383D),
                                  border: OutlineInputBorder(),
                                ),
                                items: _letters
                                    .map(
                                      (letter) => DropdownMenuItem(
                                        value: letter,
                                        child: Text(
                                          '$letter  ·  ${_samples[letter]?.length ?? 0} sampel',
                                        ),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (value) {
                                  if (value != null) {
                                    setState(() => _selectedLetter = value);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.icon(
                              onPressed: _addSample,
                              icon: const Icon(Icons.add),
                              label: const Text('Simpan sampel'),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Kumpulkan beberapa contoh untuk setiap huruf, dengan sudut dan pencahayaan bervariasi. Prediksi belum tersedia untuk huruf yang belum dilatih.',
                          style: TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton.icon(
                            onPressed: _clearSamples,
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('Hapus semua sampel'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _CornerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.orange
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    const len = 30.0;
    final w = size.width;
    final h = size.height;
    canvas.drawLine(const Offset(0, 0), const Offset(len, 0), paint);
    canvas.drawLine(const Offset(0, 0), const Offset(0, len), paint);
    canvas.drawLine(Offset(w, 0), Offset(w - len, 0), paint);
    canvas.drawLine(Offset(w, 0), Offset(w, len), paint);
    canvas.drawLine(Offset(0, h), Offset(len, h), paint);
    canvas.drawLine(Offset(0, h), Offset(0, h - len), paint);
    canvas.drawLine(Offset(w, h), Offset(w - len, h), paint);
    canvas.drawLine(Offset(w, h), Offset(w, h - len), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../core/recognition/sign_classifier.dart';
import '../core/vision/camera_geometry.dart';
import '../core/vision/hand_landmark_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Layar penerjemah abjad waktu-nyata.
///
/// Alurnya: kamera → MediaPipe Hand Landmarker (titik tangan saja) →
/// [SignClassifier] lokal. MediaPipe **tidak** menyediakan model BISINDO; huruf
/// baru bisa ditebak setelah pengguna mengumpulkan contoh untuk huruf itu.
class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  static const _letters = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', //
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  /// Jumlah frame berturut-turut dengan huruf sama sebelum dicatat ke riwayat.
  static const _stableFrames = 3;

  /// Jeda minimal antar-entri riwayat agar tidak membanjiri daftar.
  static const _historyCooldown = Duration(seconds: 3);

  /// Batas laju pembaruan UI; deteksi bisa datang lebih cepat dari 60 fps.
  static const _uiInterval = Duration(milliseconds: 80);

  HandLandmarkService _service = HandLandmarkService();
  final SignClassifier _classifier = LocalSampleClassifier();

  CameraController? _camera;
  CameraDescription? _selectedCamera;
  List<CameraDescription> _cameras = const [];

  StreamSubscription<HandDetection>? _detectionSub;
  StreamSubscription<Object>? _errorSub;

  bool _initializing = true;
  String? _error;
  String _selectedLetter = 'A';

  /// Ukuran frame stream dalam tata letak sensor (landscape).
  Size? _frameSize;
  int _rotationDegrees = 0;

  HandDetection? _detection;
  SignPrediction? _prediction;

  String? _stableLabel;
  int _stableCount = 0;
  bool _savedForRun = false;
  DateTime _lastHistoryAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastUiUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      await _classifier.load();
      await _service.start();
      _detectionSub = _service.detections.listen(_onDetection);
      _errorSub = _service.errors.listen(_onServiceError);

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('Kamera tidak ditemukan pada perangkat ini.');
      }
      _cameras = cameras;
      _selectedCamera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );
      await _openCamera(_selectedCamera!);
      if (!mounted) return;
      setState(() => _initializing = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _cameraSupported
            ? 'Gagal membuka kamera/deteksi tangan: $error'
            : 'Kamera hanya tersedia di aplikasi Android. Versi desktop ini '
                  'untuk pratinjau antarmuka, jadi pengenalan isyarat tidak '
                  'berjalan di sini.';
        _initializing = false;
      });
    }
  }

  /// Plugin kamera hanya punya implementasi Android/iOS; build desktop dipakai
  /// untuk pratinjau UI sehingga layar ini menjelaskan keterbatasannya.
  static bool get _cameraSupported =>
      defaultTargetPlatform == TargetPlatform.android;

  /// Membuka (atau membuka ulang) kamera dan mulai mengirim frame ke service.
  Future<void> _openCamera(CameraDescription description) async {
    final previous = _camera;
    _camera = null;
    _frameSize = null;
    _detection = null;
    _prediction = null;
    if (previous != null) {
      if (previous.value.isStreamingImages) {
        await previous.stopImageStream();
      }
      await previous.dispose();
    }

    final controller = CameraController(
      description,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    await controller.initialize();
    if (!mounted) {
      await controller.dispose();
      return;
    }
    _camera = controller;
    await controller.startImageStream(_onFrame);
    if (mounted) setState(() {});
  }

  /// Dipanggil untuk setiap frame kamera. Sengaja tidak `async`: konversi YUV
  /// dan antrean frame ditangani service, jadi callback ini harus kembali cepat.
  void _onFrame(CameraImage image) {
    final camera = _camera;
    if (camera == null || !camera.value.isInitialized) return;
    if (!_service.isReady) return;

    _frameSize ??= Size(image.width.toDouble(), image.height.toDouble());

    final description = camera.description;
    final rotation = uprightRotationDegrees(
      width: image.width,
      height: image.height,
      sensorOrientation: description.sensorOrientation,
      isFrontCamera: description.lensDirection == CameraLensDirection.front,
      deviceOrientation: camera.value.deviceOrientation,
    );
    _rotationDegrees = rotation;
    _service.submit(image, rotationDegrees: rotation);
  }

  void _onDetection(HandDetection detection) {
    final prediction = detection.hasHand
        ? _classifier.classify(detection.landmarks)
        : null;
    _trackStability(prediction);

    _detection = detection;
    _prediction = prediction;

    final now = DateTime.now();
    if (now.difference(_lastUiUpdate) < _uiInterval) return;
    _lastUiUpdate = now;
    if (!mounted) return;
    setState(() {});
  }

  /// Mencatat huruf ke riwayat hanya setelah beberapa frame stabil, supaya
  /// satu gestur tidak menghasilkan puluhan entri.
  void _trackStability(SignPrediction? prediction) {
    if (prediction == null) {
      _stableLabel = null;
      _stableCount = 0;
      _savedForRun = false;
      return;
    }
    if (prediction.label == _stableLabel) {
      _stableCount++;
    } else {
      _stableLabel = prediction.label;
      _stableCount = 1;
      _savedForRun = false;
    }
    if (_stableCount < _stableFrames || _savedForRun) return;

    final now = DateTime.now();
    if (now.difference(_lastHistoryAt) < _historyCooldown) return;
    _savedForRun = true;
    _lastHistoryAt = now;
    AppData.instance.addHistory(
      RecognitionResult(
        word: 'HURUF ${prediction.label}',
        confidence: prediction.confidence,
        alternatives: const [],
        time: now,
      ),
    );
  }

  void _onServiceError(Object error) {
    if (!mounted) return;
    setState(() => _error = 'Deteksi tangan berhenti: $error');
  }

  Future<void> _retry() async {
    setState(() {
      _error = null;
      _initializing = true;
      _detection = null;
      _prediction = null;
    });
    await _detectionSub?.cancel();
    await _errorSub?.cancel();
    _detectionSub = null;
    _errorSub = null;
    await _service.dispose();
    _service = HandLandmarkService();
    await _start();
  }

  Future<void> _addSample() async {
    final landmarks = _detection?.landmarks;
    if (landmarks == null || landmarks.length != 21) {
      _show('Belum ada tangan terdeteksi. Posisikan tangan di depan kamera.');
      return;
    }
    await _classifier.addSample(_selectedLetter, landmarks);
    if (!mounted) return;
    setState(() {});
    _show(
      'Sampel huruf $_selectedLetter tersimpan '
      '(${_classifier.sampleCounts[_selectedLetter] ?? 0} sampel).',
    );
  }

  Future<void> _clearSamples() async {
    final confirmed = await showDialog<bool>(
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
    if (confirmed != true) return;
    await _classifier.clearSamples();
    if (!mounted) return;
    setState(() {});
    _show('Data latihan dihapus.');
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) {
      _show('Perangkat hanya memiliki satu kamera.');
      return;
    }
    final current = _selectedCamera;
    if (current == null) return;
    final next = _cameras.firstWhere(
      (camera) => camera.lensDirection != current.lensDirection,
      orElse: () => _cameras.first,
    );
    try {
      setState(() => _initializing = true);
      await _openCamera(next);
      _selectedCamera = next;
      if (!mounted) return;
      setState(() => _initializing = false);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Tidak bisa mengganti kamera: $error';
        _initializing = false;
      });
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
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      final camera = _camera;
      _camera = null;
      if (camera != null) {
        if (camera.value.isStreamingImages) {
          camera.stopImageStream();
        }
        camera.dispose();
      }
    } else if (state == AppLifecycleState.resumed) {
      final description = _selectedCamera;
      if (description == null) return;
      _openCamera(description).catchError((Object error) {
        if (!mounted) return;
        setState(() => _error = 'Kamera gagal aktif kembali: $error');
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detectionSub?.cancel();
    _errorSub?.cancel();
    final camera = _camera;
    _camera = null;
    if (camera != null) {
      if (camera.value.isStreamingImages) camera.stopImageStream();
      camera.dispose();
    }
    _service.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cameraBg,
      appBar: AppBar(
        backgroundColor: AppColors.cameraBg,
        foregroundColor: Colors.white,
        // Tema global memakai ikon gelap untuk AppBar terang. Di layar kamera
        // ikon harus putih, termasuk tombol aksi di kanan.
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text('Penerjemah Abjad'),
        titleTextStyle: const TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.2,
          color: Colors.white,
        ),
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
                child: CircularProgressIndicator(color: AppColors.primaryOnDark),
              )
            : _error != null
            ? _CameraError(
                message: _error!,
                onRetry: _cameraSupported ? _retry : null,
              )
            : LayoutBuilder(
                builder: (context, constraints) {
                  // Di layar pendek (mis. ponsel kecil atau mode lanskap),
                  // panel latihan tidak muat bersama pratinjau. Seluruh isi
                  // dibuat dapat digulir agar tidak terjadi overflow.
                  final compact = constraints.maxHeight < 520;
                  final status = _StatusBar(
                    fps: _service.fps,
                    dropped: _service.droppedFrames,
                    sampleCount: _classifier.totalSamples,
                  );

                  if (compact) {
                    return SingleChildScrollView(
                      child: Column(
                        children: [
                          status,
                          SizedBox(height: 260, child: _buildPreview()),
                          _buildTrainingPanel(),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: [
                      status,
                      Expanded(child: _buildPreview()),
                      _buildTrainingPanel(),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _buildPreview() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final camera = _camera;
            if (camera == null || !camera.value.isInitialized) {
              return const ColoredBox(color: Colors.black);
            }
            final frameSize =
                _frameSize ??
                camera.value.previewSize ??
                const Size(640, 480);
            final transform = PreviewTransform.fit(
              frameSize: frameSize,
              rotationDegrees: _rotationDegrees,
              viewSize: Size(constraints.maxWidth, constraints.maxHeight),
              mirror: previewIsMirrored(
                isFrontCamera:
                    camera.description.lensDirection ==
                    CameraLensDirection.front,
              ),
            );

            return Stack(
              fit: StackFit.expand,
              children: [
                // Ukuran anak mengikuti frame yang diputar tegak, lalu
                // di-cover-fit; transform overlay memakai skala yang sama.
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: transform.uprightSize.width,
                    height: transform.uprightSize.height,
                    child: CameraPreview(camera),
                  ),
                ),
                IgnorePointer(
                  child: CustomPaint(
                    painter: _SkeletonPainter(
                      landmarks: _detection?.landmarks,
                      transform: transform,
                    ),
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  child: _HandBadge(detection: _detection),
                ),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: _PredictionCard(
                    prediction: _prediction,
                    detection: _detection,
                    hasSamples: _classifier.isReady,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildTrainingPanel() {
    final counts = _classifier.sampleCounts;
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: AppColors.cameraSurface,
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.tune_rounded,
                size: 14,
                color: AppColors.primaryOnDark,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Latih huruf pada perangkat ini',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _selectedLetter,
                  isExpanded: true,
                  dropdownColor: AppColors.cameraSurface,
                  iconEnabledColor: AppColors.primaryOnDark,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Huruf sampel',
                    labelStyle: AppText.onDarkMuted,
                    filled: true,
                    fillColor: AppColors.cameraBg,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      borderSide: const BorderSide(
                        color: AppColors.cameraBorder,
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppRadii.chip),
                      borderSide: const BorderSide(
                        color: AppColors.primaryOnDark,
                        width: 1.4,
                      ),
                    ),
                  ),
                  items: _letters
                      .map(
                        (letter) => DropdownMenuItem(
                          value: letter,
                          child: Text(
                            '$letter  ·  ${counts[letter] ?? 0} sampel',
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
                icon: const Icon(Icons.add, size: 18),
                label: const Text('Simpan'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          const Text(
            'Kumpulkan beberapa contoh untuk setiap huruf, dengan sudut dan '
            'pencahayaan bervariasi. Prediksi belum tersedia untuk huruf yang '
            'belum dilatih.',
            style: AppText.onDarkMuted,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: _classifier.totalSamples == 0 ? null : _clearSamples,
              icon: const Icon(Icons.delete_outline, size: 16),
              label: const Text('Hapus semua sampel'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primaryOnDark,
                disabledForegroundColor: Colors.white24,
                textStyle: const TextStyle(
                  fontFamily: AppText.fontFamily,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Baris status di atas pratinjau: indikator aktif, FPS, badge demo.
class _StatusBar extends StatelessWidget {
  const _StatusBar({
    required this.fps,
    required this.dropped,
    required this.sampleCount,
  });

  final double fps;
  final int dropped;
  final int sampleCount;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.xs,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Row(
        children: [
          const Icon(Icons.circle, color: AppColors.success, size: 8),
          const SizedBox(width: 6),
          const Expanded(
            child: Text(
              'Kamera aktif · MediaPipe',
              style: AppText.onDarkMuted,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (AppConfig.demoMode) ...[
            const TagPill.accent('MODE DEMO', icon: Icons.science_outlined),
            const SizedBox(width: 8),
          ],
          Tooltip(
            message: dropped > 0
                ? '$dropped frame dilewati karena pemrosesan belum selesai'
                : 'Tidak ada frame yang dilewati',
            child: Text(
              '${fps.toStringAsFixed(1)} fps',
              style: AppText.onDarkMuted.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text('$sampleCount sampel', style: AppText.onDarkMuted),
        ],
      ),
    );
  }
}

/// Label kecil di sudut pratinjau: ada tangan atau tidak.
class _HandBadge extends StatelessWidget {
  const _HandBadge({required this.detection});

  final HandDetection? detection;

  @override
  Widget build(BuildContext context) {
    final detection = this.detection;
    final hasHand = detection?.hasHand ?? false;
    final side = detection?.handedness ?? '';
    final text = hasHand
        ? 'Tangan terdeteksi${side.isEmpty ? '' : ' · $side'}'
        : 'Mencari tangan…';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppColors.cameraBg.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            hasHand ? Icons.pan_tool_alt_rounded : Icons.search_rounded,
            size: 13,
            color: hasHand ? AppColors.success : AppColors.primaryOnDark,
          ),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontFamily: AppText.fontFamily,
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu prediksi huruf di bawah pratinjau.
class _PredictionCard extends StatelessWidget {
  const _PredictionCard({
    required this.prediction,
    required this.detection,
    required this.hasSamples,
  });

  final SignPrediction? prediction;
  final HandDetection? detection;
  final bool hasSamples;

  @override
  Widget build(BuildContext context) {
    final prediction = this.prediction;
    final hasHand = detection?.hasHand ?? false;
    final String headline;
    if (prediction != null) {
      headline = prediction.label;
    } else if (!hasHand) {
      headline = 'Tangan belum terdeteksi';
    } else if (!hasSamples) {
      headline = 'Belum ada sampel';
    } else {
      headline = 'Belum yakin';
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        color: AppColors.cameraBg.withValues(alpha: 0.88),
        borderRadius: BorderRadius.circular(AppRadii.card),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'PREDIKSI ABJAD',
                  style: TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: AppColors.primaryOnDark,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
              if (prediction != null)
                Text(
                  '${prediction.confidence}% mirip',
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            headline,
            style: TextStyle(
              fontFamily: AppText.fontFamily,
              color: Colors.white,
              fontSize: prediction != null ? 34 : 16,
              height: 1.1,
              letterSpacing: -0.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (prediction != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: prediction.confidence / 100,
                minHeight: 6,
                backgroundColor: Colors.white24,
                valueColor: const AlwaysStoppedAnimation(
                  AppColors.primaryOnDark,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Jarak fitur ${prediction.distance.toStringAsFixed(3)} · '
              'kemiripan dengan sampel, bukan akurasi model',
              style: AppText.onDarkMuted.copyWith(fontSize: 10),
            ),
          ] else if (hasHand) ...[
            const SizedBox(height: 6),
            Text(
              hasSamples
                  ? 'Coba dekatkan tangan dan tahan posisi huruf sebentar.'
                  : 'Kumpulkan sampel huruf di panel bawah terlebih dahulu.',
              style: AppText.onDarkMuted,
            ),
          ],
        ],
      ),
    );
  }
}

class _CameraError extends StatelessWidget {
  const _CameraError({required this.message, this.onRetry});

  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.videocam_off_rounded,
              color: AppColors.primaryOnDark,
              size: 44,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(
                fontFamily: AppText.fontFamily,
                color: Colors.white,
                fontSize: 13,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Coba lagi'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.cameraBorder),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Menggambar rangka 21 titik tangan di atas pratinjau.
class _SkeletonPainter extends CustomPainter {
  const _SkeletonPainter({required this.landmarks, required this.transform});

  final List<HandLandmark>? landmarks;
  final PreviewTransform transform;

  /// Sambungan tulang standar MediaPipe Hands (0 = pergelangan).
  static const _connections = <(int, int)>[
    (0, 1), (1, 2), (2, 3), (3, 4), // jempol
    (0, 5), (5, 6), (6, 7), (7, 8), // telunjuk
    (5, 9), (9, 10), (10, 11), (11, 12), // tengah
    (9, 13), (13, 14), (14, 15), (15, 16), // manis
    (13, 17), (17, 18), (18, 19), (19, 20), // kelingking
    (0, 17), // pangkal telapak
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final points = landmarks;
    if (points == null || points.length != 21) return;

    final mapped = points
        .map((point) => transform.map(point.x, point.y))
        .toList(growable: false);

    final halo = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round;
    final bone = Paint()
      ..color = AppColors.primaryOnDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;

    for (final (from, to) in _connections) {
      canvas
        ..drawLine(mapped[from], mapped[to], halo)
        ..drawLine(mapped[from], mapped[to], bone);
    }

    final jointFill = Paint()..color = Colors.white;
    final jointRing = Paint()
      ..color = AppColors.primaryOnDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    for (final point in mapped) {
      canvas
        ..drawCircle(point, 4.5, jointFill)
        ..drawCircle(point, 4.5, jointRing);
    }
  }

  @override
  bool shouldRepaint(covariant _SkeletonPainter oldDelegate) =>
      !identical(oldDelegate.landmarks, landmarks) ||
      oldDelegate.transform != transform;
}

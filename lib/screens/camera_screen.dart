import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/auth/auth_service.dart';
import '../core/recognition/sign_classifier.dart';
import '../core/speech/device_speech_service.dart';
import '../core/vision/camera_geometry.dart';
import '../core/vision/hand_landmark_service.dart';
import '../data_store.dart';
import '../models.dart';
import '../theme.dart';
import 'fullscreen_display_screen.dart';
import 'login_screen.dart';
import 'two_way_chat_screen.dart';

enum _CameraMode { translate, train }

enum _TrainKind { pose, motion }

/// Layar penerjemah kamera minimalis dengan deteksi hingga 2 tangan.
///
/// Mode latih sampel hanya tersedia untuk Admin; Tamu dan Member melihat
/// antarmuka penerjemah yang bersih tanpa indikator teknis (tanpa FPS/debug).
class CameraScreen extends StatefulWidget {
  const CameraScreen({
    super.key,
    this.initialLetter,
    this.startInTrainingMode = false,
    this.returnToChat = false,
  });

  final String? initialLetter;
  final bool startInTrainingMode;
  final bool returnToChat;

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  static const _letters = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M', //
    'N', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];

  static const _stableFrames = 5;
  static const _stableMotionFrames = 2;
  static const _commitCooldown = Duration(milliseconds: 1400);
  static const _historyCooldown = Duration(seconds: 3);
  static const _uiInterval = Duration(milliseconds: 80);
  static const _burstTarget = 5;
  static const _motionWindowDuration = Duration(milliseconds: 2600);
  static const _motionMaxFrames = 40;
  static const _minMotionSpan = 0.42;
  static const _motionDurationMs = 2500;

  HandLandmarkService _service = HandLandmarkService(numHands: 2);
  final SignClassifier _classifier = LocalSampleClassifier();
  final MotionSampleClassifier _motionClassifier = MotionSampleClassifier();

  CameraController? _camera;
  CameraDescription? _selectedCamera;
  List<CameraDescription> _cameras = const [];

  StreamSubscription<HandDetection>? _detectionSub;
  StreamSubscription<Object>? _errorSub;

  bool _initializing = true;
  bool _paused = false;
  String? _error;
  late _CameraMode _mode;
  _TrainKind _trainKind = _TrainKind.pose;
  late String _selectedLabel;
  final List<String> _customLabels = [];

  String _composedText = '';
  int _lastConfidence = 0;

  Timer? _burstTimer;
  int _countdownSeconds = 0;
  int _burstRemaining = 0;
  int _burstCaptured = 0;
  bool _recordingMotion = false;
  int _motionElapsedMs = 0;
  final List<List<List<HandLandmark>>> _motionCaptureFrames = [];
  final List<({DateTime time, List<List<HandLandmark>> hands})> _motionWindow =
      [];

  Size? _frameSize;
  int _rotationDegrees = 0;

  HandDetection? _detection;
  SignPrediction? _prediction;

  String? _stableLabel;
  int _stableCount = 0;
  bool _committedForRun = false;
  DateTime _lastCommitAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastHistoryAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _lastUiUpdate = DateTime.fromMillisecondsSinceEpoch(0);

  bool get _isBurstRunning =>
      _countdownSeconds > 0 || _burstRemaining > 0 || _recordingMotion;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialLetter?.trim();
    _selectedLabel =
        (initial != null && initial.isNotEmpty) ? initial : 'A';
    _mode = (widget.startInTrainingMode && authRepository.currentUser.isAdmin)
        ? _CameraMode.train
        : _CameraMode.translate;
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      await _classifier.load();
      await _motionClassifier.load();
      await _service.start();
      _detectionSub = _service.detections.listen(_onDetection);
      _errorSub = _service.errors.listen(_onServiceError);

      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw Exception('Kamera tidak ditemukan.');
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
        _error = _friendlyCameraError(error);
        _initializing = false;
      });
    }
  }

  String _friendlyCameraError(Object error) {
    if (!_cameraSupported) {
      return 'Kamera hanya tersedia di perangkat Android.';
    }
    if (error is CameraException) {
      final code = error.code.toLowerCase();
      if (code.contains('access') || code.contains('permission')) {
        return 'Izin kamera belum aktif. Izinkan kamera di Pengaturan lalu coba lagi.';
      }
    }
    return 'Kamera belum dapat dibuka. Pastikan izin kamera aktif lalu coba lagi.';
  }

  static bool get _cameraSupported =>
      defaultTargetPlatform == TargetPlatform.android;

  Future<void> _closeCamera() async {
    final previous = _camera;
    _camera = null;
    _frameSize = null;
    _detection = null;
    _prediction = null;
    if (previous == null) return;
    try {
      if (previous.value.isStreamingImages) {
        await previous.stopImageStream();
      }
    } catch (_) {}
    try {
      await previous.dispose();
    } catch (_) {}
  }

  Future<void> _openCamera(CameraDescription description) async {
    await _closeCamera();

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

  void _onFrame(CameraImage image) {
    if (_paused) return;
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
    if (_paused) return;
    final handsLandmarks = detection.hands
        .map((h) => h.landmarks)
        .toList(growable: false);
    final now = DateTime.now();

    if (_recordingMotion && detection.hasHand) {
      _motionCaptureFrames.add(handsLandmarks);
    }

    SignPrediction? prediction;
    if (detection.hasHand) {
      _motionWindow.add((time: now, hands: handsLandmarks));
      _motionWindow.removeWhere(
        (entry) => now.difference(entry.time) > _motionWindowDuration,
      );
      if (_motionWindow.length > _motionMaxFrames) {
        _motionWindow.removeRange(
          0,
          _motionWindow.length - _motionMaxFrames,
        );
      }

      if (_motionClassifier.isReady && _motionWindow.length >= 8) {
        final frames = _motionWindow
            .map((e) => e.hands)
            .toList(growable: false);
        if (clipMotionSpan(frames) >= _minMotionSpan) {
          prediction = _motionClassifier.classifyMotion(frames);
        }
      }
      prediction ??= _classifier.classifyHands(handsLandmarks);
    } else {
      _motionWindow.clear();
    }

    if (_mode == _CameraMode.translate) {
      _trackStability(prediction);
    } else {
      _resetStability();
    }

    _detection = detection;
    _prediction = prediction;

    if (now.difference(_lastUiUpdate) < _uiInterval) return;
    _lastUiUpdate = now;
    if (!mounted) return;
    setState(() {});
  }

  void _resetStability() {
    _stableLabel = null;
    _stableCount = 0;
    _committedForRun = false;
  }

  void _appendLabelText(String label) {
    final clean = label.trim();
    if (clean.length <= 1) {
      _composedText += clean;
      return;
    }
    final needsSpace =
        _composedText.isNotEmpty && !_composedText.endsWith(' ');
    _composedText += '${needsSpace ? ' ' : ''}$clean ';
  }

  void _trackStability(SignPrediction? prediction) {
    if (prediction == null) {
      _resetStability();
      return;
    }
    if (prediction.label == _stableLabel) {
      _stableCount++;
    } else {
      _stableLabel = prediction.label;
      _stableCount = 1;
      _committedForRun = false;
    }
    final needed = prediction.isMotion ? _stableMotionFrames : _stableFrames;
    if (_stableCount < needed || _committedForRun) return;

    final now = DateTime.now();
    if (now.difference(_lastCommitAt) < _commitCooldown) return;

    _committedForRun = true;
    _lastCommitAt = now;
    _appendLabelText(prediction.label);
    _lastConfidence = prediction.confidence;
    if (prediction.isMotion) {
      _motionWindow.clear();
    }
    HapticFeedback.lightImpact();

    if (now.difference(_lastHistoryAt) >= _historyCooldown) {
      _lastHistoryAt = now;
      final historyLabel = prediction.label.trim().length <= 1
          ? 'HURUF ${prediction.label.trim()}'
          : prediction.label.trim();
      unawaited(
        AppData.instance.addHistory(
          RecognitionResult(
            word: historyLabel,
            confidence: prediction.confidence,
            alternatives: const [],
            time: now,
          ),
        ),
      );
    }
  }

  void _onServiceError(Object error) {
    if (!mounted) return;
    setState(() => _error = 'Deteksi terhenti. Tekan Coba lagi.');
  }

  Future<void> _retry() async {
    _cancelBurst();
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
    _service = HandLandmarkService(numHands: 2);
    await _start();
  }

  // ---- Penyusun kalimat ----

  void _appendPredictedNow() {
    final pred = _prediction;
    if (pred == null) return;
    HapticFeedback.selectionClick();
    setState(() {
      _appendLabelText(pred.label);
      _lastConfidence = pred.confidence;
      _lastCommitAt = DateTime.now();
      _committedForRun = true;
      if (pred.isMotion) _motionWindow.clear();
    });
  }

  void _appendSpace() {
    if (_composedText.isEmpty || _composedText.endsWith(' ')) return;
    HapticFeedback.selectionClick();
    setState(() => _composedText += ' ');
  }

  void _backspace() {
    if (_composedText.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() {
      _composedText = _composedText.substring(0, _composedText.length - 1);
    });
  }

  void _clearComposed() {
    if (_composedText.isEmpty) return;
    setState(() => _composedText = '');
  }

  void _showFullscreenComposed() {
    final text = _composedText.trim();
    if (text.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FullscreenDisplayScreen(text: text),
      ),
    );
  }

  Future<void> _speakComposed() async {
    final text = _composedText.trim();
    if (text.isEmpty) return;
    try {
      final ok = await DeviceSpeechService.speak(text);
      if (!ok && mounted && !DeviceSpeechService.isSupported) {
        _show('Pemutar suara tersedia di perangkat Android.');
      }
    } catch (error) {
      _show('Suara baca belum tersedia: $error');
    }
  }

  void _sendOrOpenTwoWay() {
    final text = _composedText.trim();
    if (text.isEmpty) return;
    if (widget.returnToChat) {
      Navigator.pop(context, text);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => TwoWayChatScreen(initialSignedText: text),
      ),
    );
  }

  Future<void> _saveComposedToHistory() async {
    final text = _composedText.trim();
    if (text.isEmpty) return;
    if (authRepository.currentUser.isGuest) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text('Masuk untuk menyimpan ke riwayat.'),
            action: SnackBarAction(
              label: 'Masuk',
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginScreen()),
              ),
            ),
          ),
        );
      return;
    }
    final ok = await AppData.instance.addHistory(
      RecognitionResult(
        word: text,
        confidence: _lastConfidence > 0 ? _lastConfidence : 90,
        alternatives: const [],
        time: DateTime.now(),
      ),
    );
    if (ok) {
      _show('Disimpan ke riwayat.');
    }
  }

  // ---- Latihan sampel (Admin) ----

  Future<void> _addSample() async {
    if (!authRepository.currentUser.isAdmin) return;
    final hands = _detection?.hands.map((h) => h.landmarks).toList() ?? [];
    if (hands.isEmpty) {
      _show('Posisikan 1 atau 2 tangan di depan kamera terlebih dahulu.');
      return;
    }
    try {
      HapticFeedback.mediumImpact();
      await _classifier.addHandsSample(_selectedLabel, hands);
      if (!mounted) return;
      setState(() {});
      _show(
        'Sampel pose $_selectedLabel tersimpan (${_classifier.sampleCounts[_selectedLabel] ?? 0}).',
      );
    } catch (error) {
      _show('Gagal menyimpan sampel $_selectedLabel: $error');
    }
  }

  void _startBurstCapture() {
    if (!authRepository.currentUser.isAdmin) return;
    if (_recordingMotion) {
      unawaited(_finishMotionCapture());
      return;
    }
    if (_isBurstRunning) {
      _cancelBurst();
      return;
    }
    if (_paused) {
      setState(() => _paused = false);
    }
    final isMotion = _trainKind == _TrainKind.motion;
    _motionCaptureFrames.clear();
    setState(() {
      _countdownSeconds = 3;
      _burstRemaining = isMotion ? 0 : _burstTarget;
      _burstCaptured = 0;
      _recordingMotion = false;
      _motionElapsedMs = 0;
    });
    _burstTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_countdownSeconds > 1) {
        setState(() => _countdownSeconds--);
        return;
      }
      timer.cancel();
      setState(() => _countdownSeconds = 0);
      if (isMotion) {
        _runMotionCapture();
      } else {
        _runBurstSamples();
      }
    });
  }

  void _runMotionCapture() {
    setState(() {
      _recordingMotion = true;
      _motionElapsedMs = 0;
      _motionCaptureFrames.clear();
    });
    HapticFeedback.mediumImpact();
    const tickMs = 100;
    _burstTimer = Timer.periodic(const Duration(milliseconds: tickMs), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      final nextElapsed = _motionElapsedMs + tickMs;
      if (nextElapsed >= _motionDurationMs) {
        timer.cancel();
        unawaited(_finishMotionCapture());
        return;
      }
      setState(() => _motionElapsedMs = nextElapsed);
    });
  }

  Future<void> _finishMotionCapture() async {
    _burstTimer?.cancel();
    _burstTimer = null;
    if (!mounted) return;
    final frames = List<List<List<HandLandmark>>>.from(_motionCaptureFrames);
    _motionCaptureFrames.clear();
    setState(() {
      _recordingMotion = false;
      _motionElapsedMs = 0;
    });
    if (frames.length < 4) {
      _show(
        'Tangan hanya terekam ${frames.length} frame (minimal 4). '
        'Pastikan tangan terlihat jelas lalu coba lagi.',
      );
      return;
    }
    try {
      await _motionClassifier.addMotionSample(_selectedLabel, frames);
      if (!mounted) return;
      HapticFeedback.lightImpact();
      setState(() {});
      _show(
        'Gerakan $_selectedLabel tersimpan (${_motionClassifier.sampleCounts[_selectedLabel] ?? 0}).',
      );
    } catch (error) {
      _show('Gagal menyimpan gerakan $_selectedLabel: $error');
    }
  }

  void _runBurstSamples() {
    var skipped = 0;
    _burstTimer = Timer.periodic(const Duration(milliseconds: 450), (timer) {
      if (!mounted || _burstRemaining <= 0) {
        timer.cancel();
        _finishBurst();
        return;
      }
      final hands = _detection?.hands.map((h) => h.landmarks).toList() ?? [];
      if (hands.isEmpty) {
        skipped++;
        if (skipped >= 8) {
          timer.cancel();
          _finishBurst(interrupted: true);
        }
        return;
      }
      skipped = 0;
      _burstRemaining--;
      _burstCaptured++;
      HapticFeedback.selectionClick();
      unawaited(
        _classifier
            .addHandsSample(_selectedLabel, hands)
            .then((_) {
              if (mounted) setState(() {});
            })
            .catchError((Object error) {
              _show('Gagal menyimpan sampel: $error');
            }),
      );
      if (_burstRemaining <= 0) {
        timer.cancel();
        _finishBurst();
      }
    });
  }

  void _finishBurst({bool interrupted = false}) {
    final captured = _burstCaptured;
    _burstTimer?.cancel();
    _burstTimer = null;
    if (!mounted) return;
    setState(() {
      _countdownSeconds = 0;
      _burstRemaining = 0;
      _burstCaptured = 0;
      _recordingMotion = false;
      _motionElapsedMs = 0;
    });
    if (interrupted && captured == 0) {
      _show('Tangan belum terdeteksi di kamera.');
    } else if (captured > 0) {
      _show('$captured sampel $_selectedLabel tersimpan.');
    }
  }

  void _cancelBurst() {
    _burstTimer?.cancel();
    _burstTimer = null;
    _motionCaptureFrames.clear();
    if (mounted) {
      setState(() {
        _countdownSeconds = 0;
        _burstRemaining = 0;
        _burstCaptured = 0;
        _recordingMotion = false;
        _motionElapsedMs = 0;
      });
    }
  }

  Future<void> _clearSelectedSamples() async {
    if (!authRepository.currentUser.isAdmin) return;
    try {
      if (_trainKind == _TrainKind.motion) {
        if ((_motionClassifier.sampleCounts[_selectedLabel] ?? 0) == 0) return;
        await _motionClassifier.removeSamplesFor(_selectedLabel);
        if (!mounted) return;
        setState(() {});
        _show('Sampel gerak $_selectedLabel dihapus.');
        return;
      }
      if ((_classifier.sampleCounts[_selectedLabel] ?? 0) == 0) return;
      await _classifier.removeSamplesFor(_selectedLabel);
      if (!mounted) return;
      setState(() {});
      _show('Sampel pose $_selectedLabel dihapus.');
    } catch (error) {
      _show('Gagal menghapus sampel $_selectedLabel: $error');
    }
  }

  List<String> _buildTrainingTargets() {
    final seen = <String>{};
    final result = <String>[];

    void add(String raw) {
      final clean = raw.trim();
      if (clean.isEmpty || !seen.add(clean)) return;
      result.add(clean);
    }

    // Pertahankan urutan stabil agar huruf/kata tidak berpindah tempat saat dipilih.
    for (final c in _customLabels) {
      add(c);
    }
    for (final k in _motionClassifier.sampleCounts.keys) {
      if (!_letters.contains(k)) add(k);
    }
    for (final k in _classifier.sampleCounts.keys) {
      if (!_letters.contains(k)) add(k);
    }
    for (final w in AppData.instance.words) {
      if (w.category != 'Huruf') add(w.word);
    }
    for (final l in _letters) {
      add(l);
    }
    if (!seen.contains(_selectedLabel)) {
      add(_selectedLabel);
    }
    return result;
  }

  Future<void> _promptCustomLabel() async {
    if (!authRepository.currentUser.isAdmin || _isBurstRunning) return;

    final result = await showDialog<
        ({String word, bool saveToDictionary, String meaning, String category})
    >(
      context: context,
      builder: (_) => const _CustomWordDialog(),
    );

    if (result == null || !mounted) return;

    if (result.saveToDictionary &&
        AppData.instance.findWord(result.word) == null) {
      try {
        await AppData.instance.addWord(
          word: result.word,
          meaning: result.meaning.isEmpty
              ? 'Kosakata isyarat ${result.word}.'
              : result.meaning,
          category: result.category,
        );
        if (mounted) {
          _show('"${result.word}" ditambahkan ke Kamus.');
        }
      } catch (error) {
        _show(
          error is AppDataException
              ? error.message
              : 'Kata siap dilatih di kamera, namun gagal disimpan ke Kamus: $error',
        );
      }
    }

    if (!mounted) return;
    setState(() {
      if (!_customLabels.contains(result.word)) {
        _customLabels.insert(0, result.word);
      }
      _selectedLabel = result.word;
    });
  }

  Future<void> _switchCamera() async {
    if (_cameras.length < 2) return;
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
        _error = 'Tidak bisa mengganti kamera.';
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
      _cancelBurst();
      unawaited(_closeCamera());
    } else if (state == AppLifecycleState.resumed) {
      final description = _selectedCamera;
      if (description == null) return;
      _openCamera(description).catchError((Object error) {
        if (!mounted) return;
        setState(() => _error = _friendlyCameraError(error));
      });
    }
  }

  @override
  void dispose() {
    _cancelBurst();
    WidgetsBinding.instance.removeObserver(this);
    _detectionSub?.cancel();
    _errorSub?.cancel();
    unawaited(_closeCamera());
    unawaited(_service.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cameraBg,
      appBar: AppBar(
        backgroundColor: AppColors.cameraBg,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        actionsIconTheme: const IconThemeData(color: Colors.white),
        systemOverlayStyle: SystemUiOverlayStyle.light,
        title: const Text('Kamera'),
        titleTextStyle: const TextStyle(
          fontFamily: AppText.fontFamily,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          color: Colors.white,
        ),
        actions: [
          IconButton(
            onPressed: () => setState(() {
              _paused = !_paused;
              if (_paused) _resetStability();
            }),
            tooltip: _paused ? 'Lanjutkan' : 'Jeda',
            icon: Icon(
              _paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
            ),
          ),
          IconButton(
            onPressed: _switchCamera,
            tooltip: 'Ganti kamera',
            icon: const Icon(Icons.cameraswitch_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: _initializing
            ? const Center(
                child: CircularProgressIndicator(
                  color: AppColors.primaryOnDark,
                ),
              )
            : _error != null
            ? _CameraError(
                message: _error!,
                onRetry: _cameraSupported ? _retry : null,
              )
            : ListenableBuilder(
                listenable: authRepository,
                builder: (context, _) {
                  final isAdmin = authRepository.currentUser.isAdmin;
                  final effectiveMode =
                      isAdmin ? _mode : _CameraMode.translate;

                  return Column(
                    children: [
                      if (isAdmin)
                        _ModeSwitcher(
                          mode: effectiveMode,
                          onChanged: (next) {
                            if (_isBurstRunning) _cancelBurst();
                            setState(() {
                              _mode = next;
                              _resetStability();
                            });
                          },
                        ),
                      Expanded(child: _buildPreview(effectiveMode)),
                      if (effectiveMode == _CameraMode.translate)
                        _buildComposerPanel()
                      else
                        _buildTrainingPanel(),
                    ],
                  );
                },
              ),
      ),
    );
  }

  Widget _buildPreview(_CameraMode mode) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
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

            final handCount = _paused ? 0 : (_detection?.handCount ?? 0);

            return Stack(
              fit: StackFit.expand,
              children: [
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
                      hands: _paused ? const [] : (_detection?.hands ?? const []),
                      transform: transform,
                    ),
                  ),
                ),
                if (_paused || handCount > 0)
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.cameraBg.withValues(alpha: 0.68),
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        _paused ? 'Dijeda' : '$handCount tangan',
                        style: const TextStyle(
                          fontFamily: AppText.fontFamily,
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (_isBurstRunning)
                  Positioned.fill(
                    child: _BurstOverlay(
                      letter: _selectedLabel,
                      countdown: _countdownSeconds,
                      captured: _burstCaptured,
                      total: _burstTarget,
                      isMotion: _recordingMotion,
                      motionElapsedMs: _motionElapsedMs,
                      motionDurationMs: _motionDurationMs,
                    ),
                  ),
                if (mode == _CameraMode.translate && !_paused)
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: _MinimalPredictionPill(
                      prediction: _prediction,
                      hasHand: handCount > 0,
                      onAdd: _prediction != null ? _appendPredictedNow : null,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildComposerPanel() {
    final hasText = _composedText.trim().isNotEmpty;
    final isGuest = authRepository.currentUser.isGuest;

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cameraSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.cameraBg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _composedText.isEmpty ? 'Hasil terjemahan...' : _composedText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: _composedText.isEmpty
                        ? AppText.onDarkMuted.copyWith(fontSize: 13)
                        : const TextStyle(
                            fontFamily: AppText.fontFamily,
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.0,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              _MiniIconBtn(
                icon: Icons.volume_up_rounded,
                tooltip: 'Bacakan dengan suara',
                highlighted: hasText,
                onTap: hasText ? _speakComposed : null,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _MiniIconBtn(
                icon: Icons.space_bar_rounded,
                tooltip: 'Spasi',
                onTap: hasText ? _appendSpace : null,
              ),
              const SizedBox(width: 6),
              _MiniIconBtn(
                icon: Icons.backspace_outlined,
                tooltip: 'Hapus',
                onTap: _composedText.isNotEmpty ? _backspace : null,
              ),
              const SizedBox(width: 6),
              _MiniIconBtn(
                icon: Icons.delete_sweep_outlined,
                tooltip: 'Bersihkan',
                onTap: _composedText.isNotEmpty ? _clearComposed : null,
              ),
              const Spacer(),
              if (!isGuest && !widget.returnToChat) ...[
                _MiniIconBtn(
                  icon: Icons.bookmark_add_outlined,
                  tooltip: 'Simpan ke riwayat',
                  onTap: hasText ? _saveComposedToHistory : null,
                ),
                const SizedBox(width: 6),
              ],
              _MiniIconBtn(
                icon: Icons.open_in_full_rounded,
                tooltip: 'Layar penuh',
                onTap: hasText ? _showFullscreenComposed : null,
              ),
              const SizedBox(width: 6),
              _MiniIconBtn(
                icon: widget.returnToChat
                    ? Icons.send_rounded
                    : Icons.forum_outlined,
                tooltip: widget.returnToChat
                    ? 'Kirim ke Obrolan 2 Arah'
                    : 'Balas di Obrolan 2 Arah',
                highlighted: hasText,
                onTap: hasText ? _sendOrOpenTwoWay : null,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTrainingPanel() {
    if (!authRepository.currentUser.isAdmin) {
      return const SizedBox.shrink();
    }

    final poseCounts = _classifier.sampleCounts;
    final motionCounts = _motionClassifier.sampleCounts;
    final selectedPoseCount = poseCounts[_selectedLabel] ?? 0;
    final selectedMotionCount = motionCounts[_selectedLabel] ?? 0;
    final activeCount = _trainKind == _TrainKind.motion
        ? selectedMotionCount
        : selectedPoseCount;
    final targets = _buildTrainingTargets();

    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.md,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.cameraSurface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '$_selectedLabel · $selectedPoseCount diam · $selectedMotionCount gerak',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white70,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (activeCount > 0)
                TextButton(
                  onPressed: _isBurstRunning ? null : _clearSelectedSamples,
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white60,
                    minimumSize: const Size(0, 28),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('Reset', style: TextStyle(fontSize: 11.5)),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: AppColors.cameraBg,
              borderRadius: BorderRadius.circular(AppRadii.pill),
            ),
            child: Row(
              children: [
                Expanded(
                  child: _ModeTab(
                    label: 'Pose (Diam)',
                    selected: _trainKind == _TrainKind.pose,
                    onTap: _isBurstRunning
                        ? () {}
                        : () => setState(() => _trainKind = _TrainKind.pose),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: _ModeTab(
                    label: 'Gerakan',
                    selected: _trainKind == _TrainKind.motion,
                    onTap: _isBurstRunning
                        ? () {}
                        : () => setState(() => _trainKind = _TrainKind.motion),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: targets.length + 1,
              separatorBuilder: (_, _) => const SizedBox(width: 6),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: _isBurstRunning ? null : _promptCustomLabel,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.25),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.primaryOnDark.withValues(alpha: 0.5),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: const Row(
                        children: [
                          Icon(
                            Icons.add_rounded,
                            size: 16,
                            color: AppColors.primaryOnDark,
                          ),
                          SizedBox(width: 3),
                          Text(
                            'Kata',
                            style: TextStyle(
                              fontFamily: AppText.fontFamily,
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final label = targets[index - 1];
                final totalForLabel =
                    (poseCounts[label] ?? 0) + (motionCounts[label] ?? 0);
                final selected = label == _selectedLabel;
                return InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _isBurstRunning
                      ? null
                      : () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedLabel = label);
                        },
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 42),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: selected
                          ? AppColors.primaryOnDark
                          : AppColors.cameraBg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? AppColors.primaryOnDark
                            : totalForLabel > 0
                            ? AppColors.success.withValues(alpha: 0.6)
                            : AppColors.cameraBorder,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          label,
                          style: TextStyle(
                            fontFamily: AppText.fontFamily,
                            color: selected ? AppColors.cameraBg : Colors.white,
                            fontSize: label.length > 1 ? 12.5 : 14.5,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          totalForLabel > 0 ? '$totalForLabel' : '·',
                          style: TextStyle(
                            fontFamily: AppText.fontFamily,
                            color: selected
                                ? AppColors.cameraBg
                                : totalForLabel > 0
                                ? AppColors.success
                                : Colors.white30,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            height: 1.0,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 10),
          if (_trainKind == _TrainKind.motion)
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _startBurstCapture,
                style: FilledButton.styleFrom(
                  backgroundColor: _recordingMotion
                      ? AppColors.success
                      : _isBurstRunning
                      ? AppColors.danger
                      : AppColors.primary,
                  minimumSize: const Size(0, 44),
                ),
                icon: Icon(
                  _recordingMotion
                      ? Icons.check_rounded
                      : _isBurstRunning
                      ? Icons.stop_rounded
                      : Icons.gesture_rounded,
                  size: 18,
                ),
                label: Text(
                  _recordingMotion
                      ? 'Simpan Sekarang'
                      : _isBurstRunning
                      ? 'Batal'
                      : 'Rekam Gerakan',
                ),
              ),
            )
          else
            Row(
              children: [
                Expanded(
                  flex: 3,
                  child: FilledButton.icon(
                    onPressed: _startBurstCapture,
                    style: FilledButton.styleFrom(
                      backgroundColor: _isBurstRunning
                          ? AppColors.danger
                          : AppColors.primary,
                      minimumSize: const Size(0, 44),
                    ),
                    icon: Icon(
                      _isBurstRunning
                          ? Icons.stop_rounded
                          : Icons.timer_3_rounded,
                      size: 18,
                    ),
                    label: Text(_isBurstRunning ? 'Batal' : 'Rekam 5x'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton.icon(
                    onPressed: _isBurstRunning ? null : _addSample,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.cameraBorder),
                      minimumSize: const Size(0, 44),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('+1'),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _ModeSwitcher extends StatelessWidget {
  const _ModeSwitcher({required this.mode, required this.onChanged});

  final _CameraMode mode;
  final ValueChanged<_CameraMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.cameraSurface,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          border: Border.all(color: AppColors.cameraBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: _ModeTab(
                label: 'Terjemahkan',
                selected: mode == _CameraMode.translate,
                onTap: () => onChanged(_CameraMode.translate),
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: _ModeTab(
                label: 'Latih (Admin)',
                selected: mode == _CameraMode.train,
                onTap: () => onChanged(_CameraMode.train),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.primaryOnDark : Colors.transparent,
          borderRadius: BorderRadius.circular(AppRadii.pill),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppText.fontFamily,
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? AppColors.cameraBg : const Color(0xFF9AA3B2),
          ),
        ),
      ),
    );
  }
}

class _MiniIconBtn extends StatelessWidget {
  const _MiniIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.highlighted = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onTap;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: highlighted
                ? AppColors.primaryOnDark
                : AppColors.cameraBg,
            borderRadius: BorderRadius.circular(12),
          ),
          alignment: Alignment.center,
          child: Icon(
            icon,
            size: 18,
            color: highlighted
                ? AppColors.cameraBg
                : enabled
                ? Colors.white
                : Colors.white24,
          ),
        ),
      ),
    );
  }
}

class _MinimalPredictionPill extends StatelessWidget {
  const _MinimalPredictionPill({
    required this.prediction,
    required this.hasHand,
    this.onAdd,
  });

  final SignPrediction? prediction;
  final bool hasHand;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) {
    final p = prediction;
    if (p == null) {
      return Align(
        alignment: Alignment.bottomCenter,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.cameraBg.withValues(alpha: 0.72),
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            hasHand ? 'Isyarat belum dikenali' : 'Arahkan 1 atau 2 tangan ke kamera',
            style: AppText.onDark.copyWith(fontSize: 12.5),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.cameraBg.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.cameraBorder),
      ),
      child: Row(
        children: [
          Flexible(
            flex: 2,
            child: Text(
              p.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: AppText.fontFamily,
                color: Colors.white,
                fontSize: p.label.length > 3 ? 19 : 28,
                fontWeight: FontWeight.w700,
                height: 1.05,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              p.isMotion
                  ? '${p.confidence}% cocok · gerak'
                  : '${p.confidence}% cocok',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.onDarkMuted.copyWith(fontSize: 12),
            ),
          ),
          if (onAdd != null)
            IconButton.filled(
              onPressed: onAdd,
              style: IconButton.styleFrom(
                backgroundColor: AppColors.primaryOnDark,
                foregroundColor: AppColors.cameraBg,
              ),
              tooltip: 'Tambah ${p.label}',
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
    );
  }
}

class _BurstOverlay extends StatelessWidget {
  const _BurstOverlay({
    required this.letter,
    required this.countdown,
    required this.captured,
    required this.total,
    this.isMotion = false,
    this.motionElapsedMs = 0,
    this.motionDurationMs = 2500,
  });

  final String letter;
  final int countdown;
  final int captured;
  final int total;
  final bool isMotion;
  final int motionElapsedMs;
  final int motionDurationMs;

  @override
  Widget build(BuildContext context) {
    final isCountdown = countdown > 0;
    final remainingSec =
        ((motionDurationMs - motionElapsedMs).clamp(0, motionDurationMs) /
                1000.0)
            .toStringAsFixed(1);
    final progress = motionDurationMs <= 0
        ? 0.0
        : (motionElapsedMs / motionDurationMs).clamp(0.0, 1.0);

    return ColoredBox(
      color: Colors.black.withValues(alpha: 0.42),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.cameraBg.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                isCountdown
                    ? 'Siapkan $letter'
                    : isMotion
                    ? 'Gerakkan $letter...'
                    : 'Merekam $letter',
                style: AppText.onDark,
              ),
              const SizedBox(height: 6),
              if (isMotion) ...[
                Text(
                  '$remainingSec dtk',
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: AppColors.primaryOnDark,
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: 140,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      backgroundColor: Colors.white12,
                      color: AppColors.primaryOnDark,
                      minHeight: 5,
                    ),
                  ),
                ),
              ] else
                Text(
                  isCountdown ? '$countdown' : '$captured/$total',
                  style: const TextStyle(
                    fontFamily: AppText.fontFamily,
                    color: Colors.white,
                    fontSize: 38,
                    fontWeight: FontWeight.w700,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomWordDialog extends StatefulWidget {
  const _CustomWordDialog();

  @override
  State<_CustomWordDialog> createState() => _CustomWordDialogState();
}

class _CustomWordDialogState extends State<_CustomWordDialog> {
  final _wordCtrl = TextEditingController();
  final _meaningCtrl = TextEditingController();
  bool _saveToDict = false;
  late String _category = AppData.categories.firstWhere(
    (c) => c != 'Huruf',
    orElse: () => AppData.categories.first,
  );
  String? _validationError;

  @override
  void dispose() {
    _wordCtrl.dispose();
    _meaningCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final word = _wordCtrl.text.trim();
    if (word.isEmpty) {
      setState(() => _validationError = 'Tuliskan kata atau label dahulu.');
      return;
    }
    Navigator.pop(context, (
      word: word,
      saveToDictionary: _saveToDict,
      meaning: _meaningCtrl.text.trim(),
      category: _category,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Tambah Kata / Label'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _wordCtrl,
              autofocus: true,
              textCapitalization: TextCapitalization.words,
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: 'Kata atau frasa',
                hintText: 'Contoh: Halo, Nama Saya, Kampus',
                errorText: _validationError,
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Simpan juga ke Kamus'),
              value: _saveToDict,
              onChanged: (v) => setState(() => _saveToDict = v),
            ),
            if (_saveToDict) ...[
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Kategori'),
                items: [
                  for (final c in AppData.categories)
                    DropdownMenuItem(value: c, child: Text(c)),
                ],
                onChanged: (v) => setState(() => _category = v ?? _category),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _meaningCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Arti singkat',
                  hintText: 'Contoh: Sapaan menyapa seseorang',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Pilih'),
        ),
      ],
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
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              style: AppText.onDark,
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

/// Menggambar rangka hingga 2 tangan di atas pratinjau.
class _SkeletonPainter extends CustomPainter {
  const _SkeletonPainter({required this.hands, required this.transform});

  final List<DetectedHand> hands;
  final PreviewTransform transform;

  static const _connections = <(int, int)>[
    (0, 1), (1, 2), (2, 3), (3, 4),
    (0, 5), (5, 6), (6, 7), (7, 8),
    (5, 9), (9, 10), (10, 11), (11, 12),
    (9, 13), (13, 14), (14, 15), (15, 16),
    (13, 17), (17, 18), (18, 19), (19, 20),
    (0, 17),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    if (hands.isEmpty) return;

    final halo = Paint()
      ..color = Colors.black.withValues(alpha: 0.42)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6.5
      ..strokeCap = StrokeCap.round;
    final bone = Paint()
      ..color = AppColors.primaryOnDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round;
    final jointFill = Paint()..color = Colors.white;
    final jointRing = Paint()
      ..color = AppColors.primaryOnDark
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8;

    for (final hand in hands) {
      final points = hand.landmarks;
      if (points.length != 21) continue;

      final mapped = points
          .map((point) => transform.map(point.x, point.y))
          .toList(growable: false);

      for (final (from, to) in _connections) {
        canvas
          ..drawLine(mapped[from], mapped[to], halo)
          ..drawLine(mapped[from], mapped[to], bone);
      }

      for (final point in mapped) {
        canvas
          ..drawCircle(point, 4.0, jointFill)
          ..drawCircle(point, 4.0, jointRing);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SkeletonPainter oldDelegate) =>
      !identical(oldDelegate.hands, hands) ||
      oldDelegate.transform != transform;
}

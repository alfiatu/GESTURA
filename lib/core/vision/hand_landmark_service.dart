import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'yuv420_to_rgba.dart';

/// Satu titik tangan dari MediaPipe, ternormalisasi terhadap frame kamera.
class HandLandmark {
  const HandLandmark({required this.x, required this.y, required this.z});

  final double x;
  final double y;
  final double z;

  List<double> toList() => [x, y, z];

  @override
  String toString() =>
      'HandLandmark(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, '
      '${z.toStringAsFixed(3)})';
}

/// Satu tangan yang terdeteksi beserta 21 titiknya.
class DetectedHand {
  const DetectedHand({
    required this.landmarks,
    required this.handedness,
  });

  final List<HandLandmark> landmarks;
  final String handedness;
}

/// Hasil deteksi tangan untuk satu frame (mendukung 1 maupun 2 tangan).
class HandDetection {
  const HandDetection({
    required this.hands,
    required this.timestampMs,
  });

  const HandDetection.empty(this.timestampMs) : hands = const [];

  /// Daftar tangan yang terdeteksi (0, 1, atau 2 tangan).
  final List<DetectedHand> hands;

  final int timestampMs;

  bool get hasHand => hands.isNotEmpty;

  int get handCount => hands.length;

  /// Titik tangan pertama untuk kompatibilitas atau tampilan sederhana.
  List<HandLandmark> get landmarks =>
      hands.isNotEmpty ? hands.first.landmarks : const [];

  String get handedness =>
      hands.isNotEmpty ? hands.first.handedness : '';
}

/// Pembungkus tipis `HandLandmarker` MediaPipe dalam mode live stream (hingga 2 tangan).
class HandLandmarkService {
  HandLandmarkService({this.numHands = 2});

  final int numHands;

  HandLandmarker? _task;
  StreamSubscription<HandLandmarkerResult>? _subscription;
  final StreamController<HandDetection> _detections =
      StreamController<HandDetection>.broadcast();
  final StreamController<Object> _errors = StreamController<Object>.broadcast();
  final Stopwatch _clock = Stopwatch();

  int _lastTimestamp = -1;
  bool _started = false;
  bool _failed = false;

  Stream<HandDetection> get detections => _detections.stream;
  Stream<Object> get errors => _errors.stream;
  bool get isReady => _task != null && !_failed;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    try {
      final task = await HandLandmarker.create(
        HandLandmarkerOptions(
          model: VisionModels.handLandmarker,
          runningMode: RunningMode.liveStream,
          numHands: numHands,
          minHandDetectionConfidence: 0.5,
          minHandPresenceConfidence: 0.5,
          minTrackingConfidence: 0.5,
        ),
      );
      _task = task;
      _clock.start();
      _subscription = task.results.listen(
        _handleResult,
        onError: _handleError,
        cancelOnError: true,
      );
    } catch (error) {
      _failed = true;
      _started = false;
      rethrow;
    }
  }

  void submit(CameraImage image, {required int rotationDegrees}) {
    final task = _task;
    if (task == null || _failed) return;

    final timestamp = _nextTimestamp();
    try {
      task.detectAsync(
        VisionImage.deferred(() => _toVisionImage(image)),
        timestampMilliseconds: timestamp,
        rotationDegrees: rotationDegrees,
      );
    } catch (error) {
      _handleError(error);
    }
  }

  int _nextTimestamp() {
    final now = _clock.elapsedMilliseconds;
    _lastTimestamp = now > _lastTimestamp ? now : _lastTimestamp + 1;
    return _lastTimestamp;
  }

  VisionImage _toVisionImage(CameraImage image) {
    final planes = image.planes;
    if (image.format.group == ImageFormatGroup.bgra8888 && planes.length == 1) {
      final plane = planes.first;
      return VisionImage.fromPixels(
        pixels: plane.bytes,
        width: image.width,
        height: image.height,
        bytesPerRow: plane.bytesPerRow,
        format: VisionPixelFormat.bgra,
      );
    }
    if (image.format.group == ImageFormatGroup.yuv420 && planes.length == 3) {
      final rgba = yuv420ToRgba(
        width: image.width,
        height: image.height,
        y: planes[0].bytes,
        u: planes[1].bytes,
        v: planes[2].bytes,
        yRowStride: planes[0].bytesPerRow,
        uvRowStride: planes[1].bytesPerRow,
        vRowStride: planes[2].bytesPerRow,
        yPixelStride: planes[0].bytesPerPixel ?? 1,
        uvPixelStride: planes[1].bytesPerPixel ?? 1,
        vPixelStride: planes[2].bytesPerPixel ?? 1,
      );
      return VisionImage.fromPixels(
        pixels: rgba,
        width: image.width,
        height: image.height,
        format: VisionPixelFormat.rgba,
      );
    }
    throw StateError('Format kamera tidak didukung: ${image.format.group}');
  }

  void _handleResult(HandLandmarkerResult result) {
    final rawHands = result.handLandmarks;
    if (rawHands.isEmpty) {
      _emit(HandDetection.empty(result.timestampMilliseconds ?? 0));
      return;
    }

    final detected = <DetectedHand>[];
    for (var i = 0; i < rawHands.length; i++) {
      final points = rawHands[i]
          .map((p) => HandLandmark(x: p.x, y: p.y, z: p.z))
          .toList(growable: false);
      if (points.length != 21) continue;
      final side = i < result.handedness.length && result.handedness[i].isNotEmpty
          ? (result.handedness[i].first.categoryName ?? '')
          : '';
      detected.add(DetectedHand(landmarks: points, handedness: side));
    }

    if (detected.isEmpty) {
      _emit(HandDetection.empty(result.timestampMilliseconds ?? 0));
      return;
    }

    _emit(
      HandDetection(
        hands: List.unmodifiable(detected),
        timestampMs: result.timestampMilliseconds ?? 0,
      ),
    );
  }

  void _emit(HandDetection detection) {
    if (!_detections.isClosed) _detections.add(detection);
  }

  void _handleError(Object error, [StackTrace? stackTrace]) {
    if (_failed) return;
    _failed = true;
    debugPrint('MediaPipe hand landmark error: $error');
    if (!_errors.isClosed) _errors.add(error);
  }

  Future<void> dispose() async {
    final subscription = _subscription;
    _subscription = null;
    final task = _task;
    _task = null;
    await subscription?.cancel();
    await task?.dispose();
    await _detections.close();
    await _errors.close();
    _clock.stop();
  }
}

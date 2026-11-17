import 'dart:async';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:mediapipe_vision/mediapipe_vision.dart';

import 'yuv420_to_rgba.dart';

/// Satu titik tangan dari MediaPipe, ternormalisasi terhadap frame kamera.
class HandLandmark {
  const HandLandmark({required this.x, required this.y, required this.z});

  /// Koordinat horizontal relatif lebar frame (0..1).
  final double x;

  /// Koordinat vertikal relatif tinggi frame (0..1).
  final double y;

  /// Kedalaman relatif; nilainya lebih kecil saat tangan lebih dekat kamera.
  final double z;

  List<double> toList() => [x, y, z];

  @override
  String toString() =>
      'HandLandmark(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)}, '
      '${z.toStringAsFixed(3)})';
}

/// Hasil deteksi tangan untuk satu frame.
///
/// Frame tanpa tangan tetap dilaporkan (dengan [landmarks] kosong) supaya layar
/// bisa menghapus overlay dan mengosongkan prediksi, bukan menampilkan hasil
/// lama seolah-olah masih valid.
class HandDetection {
  const HandDetection({
    required this.landmarks,
    required this.handedness,
    required this.timestampMs,
  });

  const HandDetection.empty(this.timestampMs)
    : landmarks = const [],
      handedness = '';

  /// 21 titik tangan, kosong bila tidak ada tangan terdeteksi.
  final List<HandLandmark> landmarks;

  /// `Left` atau `Right` menurut model, kosong bila tidak ada tangan.
  final String handedness;

  final int timestampMs;

  bool get hasHand => landmarks.length == 21;
}

/// Pembungkus tipis `HandLandmarker` resmi MediaPipe dalam mode live stream.
///
/// Tanggung jawab kelas ini hanya tiga: menyiapkan task sekali, mengubah frame
/// kamera menjadi `VisionImage`, dan meneruskan hasil ke layar. Logika
/// pengenalan huruf sengaja tidak ada di sini (lihat `SignClassifier`).
class HandLandmarkService {
  HandLandmarkService({this.numHands = 1});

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

  int _resultsThisWindow = 0;
  int _windowStartMs = 0;
  double _fps = 0;

  /// Deteksi per frame yang benar-benar dijalankan MediaPipe.
  Stream<HandDetection> get detections => _detections.stream;

  /// Kegagalan runtime. Setelah error, layar perlu membuat service baru.
  Stream<Object> get errors => _errors.stream;

  bool get isReady => _task != null && !_failed;

  /// Perkiraan jumlah frame yang selesai diproses per detik.
  double get fps => _fps;

  /// Frame yang diterima tetapi dilewati karena task masih sibuk.
  int get droppedFrames => _task?.droppedFrames ?? 0;

  /// Membuka task MediaPipe. Aman dipanggil sekali; panggilan berikutnya
  /// diabaikan.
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
      _windowStartMs = 0;
      // Listener harus terpasang sebelum frame pertama dikirim.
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

  /// Mengirim satu frame kamera ke MediaPipe.
  ///
  /// Konversi YUV dilakukan malas lewat [VisionImage.deferred]: frame yang
  /// langsung digantikan frame lebih baru tidak pernah dikonversi. Task sendiri
  /// yang mengatur antrean, jadi pemanggil tidak perlu membatasi laju.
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

  /// Timestamp wajib naik ketat; dua frame bisa tiba pada milidetik yang sama.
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
    _countFrame();
    final hands = result.handLandmarks;
    if (hands.isEmpty) {
      _emit(HandDetection.empty(result.timestampMilliseconds ?? 0));
      return;
    }
    final points = hands.first
        .map((p) => HandLandmark(x: p.x, y: p.y, z: p.z))
        .toList(growable: false);
    if (points.length != 21) {
      _emit(HandDetection.empty(result.timestampMilliseconds ?? 0));
      return;
    }
    final handedness = result.handedness.isNotEmpty
        ? result.handedness.first.first.categoryName ?? ''
        : '';
    _emit(
      HandDetection(
        landmarks: points,
        handedness: handedness,
        timestampMs: result.timestampMilliseconds ?? 0,
      ),
    );
  }

  void _countFrame() {
    final now = _clock.elapsedMilliseconds;
    _resultsThisWindow++;
    final elapsed = now - _windowStartMs;
    if (elapsed >= 1000) {
      _fps = _resultsThisWindow * 1000 / elapsed;
      _resultsThisWindow = 0;
      _windowStartMs = now;
    }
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

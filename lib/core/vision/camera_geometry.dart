import 'dart:ui' show Offset, Size;

import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart' show DeviceOrientation;

/// Geometri kamera yang dipakai bersama oleh pratinjau dan overlay skeleton.
///
/// Aturan di sini diadaptasi dari galeri resmi `flutter-mediapipe`, yang
/// menurunkannya dari pengujian pada perangkat Android dan iOS sungguhan.
/// Semua perhitungan rotasi dan pencerminan sengaja dikumpulkan di satu
/// tempat supaya overlay tidak "menebak" sendiri di tiap layar.

/// Rotasi searah jarum jam (derajat) agar frame kamera tegak sesuai orientasi
/// perangkat saat ini. Nilainya juga yang diteruskan ke MediaPipe sebagai
/// `rotationDegrees`.
///
/// - **Android**: rumus gabungan `(sensor +/- rotasiPerangkat) % 360`; tandanya
///   bergantung pada sisi lensa.
/// - **iOS**: plugin memutar pratinjau tetapi tidak frame stream, jadi frame
///   tiba dalam tata letak sensor.
/// - **Platform lain**: frame sudah tegak, tidak perlu rotasi.
int uprightRotationDegrees({
  required int width,
  required int height,
  required int sensorOrientation,
  required bool isFrontCamera,
  required DeviceOrientation deviceOrientation,
}) {
  if (defaultTargetPlatform == TargetPlatform.iOS) {
    final portrait =
        deviceOrientation == DeviceOrientation.portraitUp ||
        deviceOrientation == DeviceOrientation.portraitDown;
    if (!portrait || height >= width) return 0;
    return sensorOrientation == 90 || sensorOrientation == 270
        ? sensorOrientation
        : 0;
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    final deviceRotation = switch (deviceOrientation) {
      DeviceOrientation.portraitUp => 0,
      DeviceOrientation.landscapeLeft => 90,
      DeviceOrientation.portraitDown => 180,
      DeviceOrientation.landscapeRight => 270,
    };
    final total = isFrontCamera
        ? (sensorOrientation + deviceRotation) % 360
        : (sensorOrientation - deviceRotation + 360) % 360;
    return total == 90 || total == 180 || total == 270 ? total : 0;
  }
  return 0;
}

/// Apakah pratinjau dicerminkan sementara frame yang dikirim ke model tidak.
///
/// Android mencerminkan pratinjau kamera depan tetapi mengirim buffer apa
/// adanya, sehingga overlay harus dibalik agar menempel pada tangan yang
/// benar-benar dilihat pengguna.
bool previewIsMirrored({required bool isFrontCamera}) =>
    (defaultTargetPlatform == TargetPlatform.android && isFrontCamera) ||
    defaultTargetPlatform == TargetPlatform.windows;

/// Rasio aspek kotak yang ditempati pratinjau.
///
/// `CameraController.value.aspectRatio` mengikuti sensor (landscape).
/// `CameraPreview` membaliknya saat perangkat portrait.
double previewAspectRatio(
  double cameraAspectRatio,
  DeviceOrientation deviceOrientation,
) {
  final portrait =
      deviceOrientation == DeviceOrientation.portraitUp ||
      deviceOrientation == DeviceOrientation.portraitDown;
  if (cameraAspectRatio == 0) return 1;
  return portrait ? 1 / cameraAspectRatio : cameraAspectRatio;
}

/// Memetakan koordinat landmark ternormalisasi ke kotak pratinjau.
///
/// MediaPipe melaporkan koordinat relatif terhadap frame apa adanya dari
/// kamera, sebelum rotasi. Pratinjau menampilkan frame itu setelah diputar
/// tegak dan mungkin dicerminkan, jadi landmark harus menempuh jalur yang sama:
/// putar, cerminkan, skalakan ke ukuran piksel tegak, lalu cover-fit ke widget.
class PreviewTransform {
  const PreviewTransform({
    required this.quarterTurns,
    required this.mirror,
    required this.uprightSize,
    required this.scale,
    required this.offsetX,
    required this.offsetY,
  });

  /// Cover-fit frame [frameSize] yang diputar [rotationDegrees] searah jarum
  /// jam ke dalam kotak [viewSize].
  factory PreviewTransform.fit({
    required Size frameSize,
    required int rotationDegrees,
    required Size viewSize,
    required bool mirror,
  }) {
    final quarterTurns = (rotationDegrees ~/ 90) % 4;
    final upright = quarterTurns.isOdd
        ? Size(frameSize.height, frameSize.width)
        : frameSize;
    // Skalakan dengan rasio terbesar agar frame menutupi kotak, lalu pusatkan
    // sumbu yang meluber.
    final double scale;
    var offsetX = 0.0;
    var offsetY = 0.0;
    if (upright.isEmpty || viewSize.isEmpty) {
      scale = 1;
    } else if (upright.width / upright.height >
        viewSize.width / viewSize.height) {
      scale = viewSize.height / upright.height;
      offsetX = (viewSize.width - upright.width * scale) / 2;
    } else {
      scale = viewSize.width / upright.width;
      offsetY = (viewSize.height - upright.height * scale) / 2;
    }
    return PreviewTransform(
      quarterTurns: quarterTurns,
      mirror: mirror,
      uprightSize: upright,
      scale: scale,
      offsetX: offsetX,
      offsetY: offsetY,
    );
  }

  /// Jumlah putaran 90° searah jarum jam agar frame tegak.
  final int quarterTurns;

  /// Apakah sumbu x dicerminkan, untuk pratinjau kamera depan.
  final bool mirror;

  /// Ukuran frame dalam piksel setelah rotasi.
  final Size uprightSize;

  /// Skala seragam dari piksel tegak ke kotak pratinjau.
  final double scale;

  /// Offset horizontal setelah penskalaan.
  final double offsetX;

  /// Offset vertikal setelah penskalaan.
  final double offsetY;

  /// Memetakan titik ternormalisasi pada frame asli ke kotak pratinjau.
  Offset map(double x, double y) {
    final (rotatedX, rotatedY) = switch (quarterTurns) {
      1 => (1 - y, x),
      2 => (1 - x, 1 - y),
      3 => (y, 1 - x),
      _ => (x, y),
    };
    return mapUpright(rotatedX, rotatedY);
  }

  /// Memetakan titik ternormalisasi pada frame yang sudah tegak.
  Offset mapUpright(double x, double y) => Offset(
    (mirror ? 1 - x : x) * uprightSize.width * scale + offsetX,
    y * uprightSize.height * scale + offsetY,
  );

  @override
  bool operator ==(Object other) =>
      other is PreviewTransform &&
      other.quarterTurns == quarterTurns &&
      other.mirror == mirror &&
      other.uprightSize == uprightSize &&
      other.scale == scale &&
      other.offsetX == offsetX &&
      other.offsetY == offsetY;

  @override
  int get hashCode =>
      Object.hash(quarterTurns, mirror, uprightSize, scale, offsetX, offsetY);
}

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Status hasil deteksi lokasi perangkat.
enum LocationDetectStatus {
  ok,
  permissionDenied,
  permissionPermanentlyDenied,
  serviceDisabled,
  unsupportedPlatform,
  unavailable,
}

/// Hasil deteksi lokasi HP beserta wilayah komunitas terdekat.
class DetectedLocation {
  const DetectedLocation({
    required this.status,
    required this.region,
    this.cityLabel = '',
    this.districtLabel = '',
    this.accuracyMeters,
    this.latitude,
    this.longitude,
  });

  final LocationDetectStatus status;

  /// Wilayah komunitas terdekat yang cocok dengan daftar konten Beranda
  /// (Malang, Surabaya, Yogyakarta, Jakarta, atau Nasional).
  final String region;

  /// Nama kota/kabupaten asli hasil pembacaan GPS/Geocoder (mis. "Kota Malang").
  final String cityLabel;

  /// Kecamatan/area spesifik (opsional).
  final String districtLabel;

  /// Perkiraan akurasi dalam meter.
  final double? accuracyMeters;
  final double? latitude;
  final double? longitude;

  bool get isOk => status == LocationDetectStatus.ok;
}

/// Layanan deteksi lokasi perangkat berakurasi tinggi menggunakan GPS & jaringan
/// Android melalui `MethodChannel("com.gestura.app/location")` + pencocokan
/// kota/kabupaten Indonesia dan fallback jarak Haversine.
class DeviceLocationService {
  const DeviceLocationService._();

  static const MethodChannel _channel = MethodChannel('com.gestura.app/location');

  static const _cityCenters =
      <({String region, String label, double lat, double lng})>[
    (region: 'Malang', label: 'Malang', lat: -7.9666, lng: 112.6326),
    (region: 'Surabaya', label: 'Surabaya', lat: -7.2575, lng: 112.7521),
    (region: 'Yogyakarta', label: 'Yogyakarta', lat: -7.7956, lng: 110.3695),
    (region: 'Jakarta', label: 'Jakarta', lat: -6.2088, lng: 106.8456),
  ];

  static Future<bool> hasPermission() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final granted = await _channel.invokeMethod<bool>('hasPermission');
      return granted ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<DetectedLocation> detect() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return const DetectedLocation(
        status: LocationDetectStatus.unsupportedPlatform,
        region: 'Malang',
      );
    }

    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'detectLocation',
      );
      if (raw == null) {
        return const DetectedLocation(
          status: LocationDetectStatus.unavailable,
          region: 'Malang',
        );
      }

      final status = raw['status'] as String?;
      switch (status) {
        case 'permission_denied':
          return const DetectedLocation(
            status: LocationDetectStatus.permissionDenied,
            region: 'Malang',
          );
        case 'permission_permanently_denied':
          return const DetectedLocation(
            status: LocationDetectStatus.permissionPermanentlyDenied,
            region: 'Malang',
          );
        case 'service_disabled':
          return const DetectedLocation(
            status: LocationDetectStatus.serviceDisabled,
            region: 'Malang',
          );
        case 'ok':
          final lat = (raw['latitude'] as num?)?.toDouble();
          final lng = (raw['longitude'] as num?)?.toDouble();
          final accuracy = (raw['accuracy'] as num?)?.toDouble();
          final district = (raw['district'] as String?)?.trim() ?? '';
          final city = (raw['city'] as String?)?.trim() ?? '';
          final adminArea = (raw['adminArea'] as String?)?.trim() ?? '';
          final mapped = resolveNearestRegion(
            district: district,
            city: city,
            adminArea: adminArea,
            latitude: lat,
            longitude: lng,
          );
          return DetectedLocation(
            status: LocationDetectStatus.ok,
            region: mapped.region,
            cityLabel: mapped.cityLabel,
            districtLabel: district,
            accuracyMeters: accuracy,
            latitude: lat,
            longitude: lng,
          );
        default:
          return const DetectedLocation(
            status: LocationDetectStatus.unavailable,
            region: 'Malang',
          );
      }
    } catch (error) {
      debugPrint('Gagal mendeteksi lokasi HP: $error');
      return const DetectedLocation(
        status: LocationDetectStatus.unavailable,
        region: 'Malang',
      );
    }
  }

  /// Memetakan nama kecamatan/kota/provinsi atau koordinat GPS ke wilayah
  /// komunitas terdekat dengan prioritas wilayah kabupaten/kota lebih dulu,
  /// lalu jarak koordinat GPS, lalu provinsi.
  @visibleForTesting
  static ({String region, String cityLabel}) resolveNearestRegion({
    String district = '',
    String city = '',
    String adminArea = '',
    double? latitude,
    double? longitude,
  }) {
    final cityText = '$district $city'.toLowerCase();
    String? byCity;
    if (_matchesAny(cityText, const [
      'malang',
      'batu',
      'kepanjen',
      'singosari',
      'lawang',
      'blitar',
      'kediri',
      'pasuruan',
      'probolinggo',
      'lumajang',
      'tulungagung',
    ])) {
      byCity = 'Malang';
    } else if (_matchesAny(cityText, const [
      'surabaya',
      'sidoarjo',
      'gresik',
      'mojokerto',
      'lamongan',
      'jombang',
      'bangkalan',
      'tuban',
      'madiun',
    ])) {
      byCity = 'Surabaya';
    } else if (_matchesAny(cityText, const [
      'yogyakarta',
      'jogja',
      'sleman',
      'bantul',
      'kulon progo',
      'gunungkidul',
      'solo',
      'surakarta',
      'klaten',
      'magelang',
      'semarang',
      'salatiga',
      'purwokerto',
    ])) {
      byCity = 'Yogyakarta';
    } else if (_matchesAny(cityText, const [
      'jakarta',
      'bogor',
      'depok',
      'tangerang',
      'bekasi',
      'bandung',
      'cimahi',
      'cirebon',
      'serang',
    ])) {
      byCity = 'Jakarta';
    }

    final cleanCity = city.isNotEmpty
        ? city
        : (district.isNotEmpty ? district : '');

    if (byCity != null) {
      return (
        region: byCity,
        cityLabel: cleanCity.isNotEmpty ? cleanCity : byCity,
      );
    }

    if (latitude != null && longitude != null) {
      var closest = _cityCenters.first;
      var bestKm = double.infinity;
      for (final center in _cityCenters) {
        final km = _haversineKm(latitude, longitude, center.lat, center.lng);
        if (km < bestKm) {
          bestKm = km;
          closest = center;
        }
      }
      final region = bestKm <= 450 ? closest.region : 'Nasional';
      final label = cleanCity.isNotEmpty
          ? cleanCity
          : (region == 'Nasional' ? 'Indonesia' : closest.label);
      return (region: region, cityLabel: label);
    }

    final adminLower = adminArea.toLowerCase();
    if (adminLower.contains('jawa timur')) {
      return (region: 'Surabaya', cityLabel: cleanCity.isNotEmpty ? cleanCity : 'Jawa Timur');
    }
    if (adminLower.contains('yogyakarta') || adminLower.contains('jawa tengah')) {
      return (region: 'Yogyakarta', cityLabel: cleanCity.isNotEmpty ? cleanCity : 'Yogyakarta');
    }
    if (adminLower.contains('jakarta') ||
        adminLower.contains('jawa barat') ||
        adminLower.contains('banten')) {
      return (region: 'Jakarta', cityLabel: cleanCity.isNotEmpty ? cleanCity : 'Jakarta');
    }

    return (
      region: 'Nasional',
      cityLabel: cleanCity.isNotEmpty ? cleanCity : 'Indonesia',
    );
  }

  static bool _matchesAny(String text, List<String> keywords) {
    for (final k in keywords) {
      if (text.contains(k)) return true;
    }
    return false;
  }

  static double _haversineKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const r = 6371.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return r * c;
  }

  static double _degToRad(double deg) => deg * math.pi / 180;
}

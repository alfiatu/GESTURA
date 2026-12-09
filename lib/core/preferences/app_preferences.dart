import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../location/device_location_service.dart';

/// Pilihan skala ukuran huruf untuk aksesibilitas lintas layar.
enum TextScalePreset {
  small('Kecil', 0.90),
  normal('Normal', 1.00),
  large('Besar', 1.15),
  extraLarge('Sangat Besar', 1.30);

  const TextScalePreset(this.label, this.factor);

  final String label;
  final double factor;
}

/// Preferensi pengguna yang tersimpan di perangkat:
/// - Tema aplikasi (Sistem / Terang / Gelap)
/// - Skala ukuran huruf
/// - Wilayah komunitas terdekat (dapat dideteksi otomatis dari GPS HP atau dipilih manual)
class AppPreferences extends ChangeNotifier {
  AppPreferences._([this._prefs]);

  static final AppPreferences instance = AppPreferences._();

  @visibleForTesting
  factory AppPreferences.forTesting([SharedPreferences? prefs]) =>
      AppPreferences._(prefs);

  static const _themeKey = 'gestura_theme_mode_v1';
  static const _textScaleKey = 'gestura_text_scale_v1';
  static const _regionKey = 'gestura_community_region_v1';
  static const _detectedCityKey = 'gestura_detected_city_v1';
  static const _detectedDistrictKey = 'gestura_detected_district_v1';
  static const _autoLocationKey = 'gestura_auto_location_v1';

  static const defaultRegion = 'Malang';

  SharedPreferences? _prefs;
  ThemeMode _themeMode = ThemeMode.system;
  TextScalePreset _textScale = TextScalePreset.normal;
  String _selectedRegion = defaultRegion;
  String _detectedCity = '';
  String _detectedDistrict = '';
  double? _accuracyMeters;
  bool _isFromDeviceLocation = false;
  bool _detectingLocation = false;

  ThemeMode get themeMode => _themeMode;
  TextScalePreset get textScale => _textScale;
  String get selectedRegion => _selectedRegion;
  String get detectedCity => _detectedCity;
  String get detectedDistrict => _detectedDistrict;
  double? get accuracyMeters => _accuracyMeters;
  bool get isFromDeviceLocation => _isFromDeviceLocation;
  bool get isDetectingLocation => _detectingLocation;

  /// Label ringkas untuk chip lokasi di Beranda & Profil.
  String get locationDisplayLabel {
    if (_isFromDeviceLocation) {
      if (_detectedDistrict.isNotEmpty &&
          _detectedCity.isNotEmpty &&
          !_detectedCity.toLowerCase().contains(_detectedDistrict.toLowerCase())) {
        return '$_detectedDistrict, $_detectedCity';
      }
      if (_detectedCity.isNotEmpty) return _detectedCity;
    }
    return _selectedRegion;
  }

  String get themeModeLabel => switch (_themeMode) {
    ThemeMode.system => 'Ikuti sistem',
    ThemeMode.light => 'Terang',
    ThemeMode.dark => 'Gelap',
  };

  Future<void> initialize() async {
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      final savedTheme = prefs.getString(_themeKey);
      _themeMode = switch (savedTheme) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

      final savedScale = prefs.getString(_textScaleKey);
      _textScale = TextScalePreset.values.firstWhere(
        (preset) => preset.name == savedScale,
        orElse: () => TextScalePreset.normal,
      );

      final savedRegion = prefs.getString(_regionKey)?.trim();
      if (savedRegion != null && savedRegion.isNotEmpty) {
        _selectedRegion = savedRegion;
      }
      _detectedCity = prefs.getString(_detectedCityKey)?.trim() ?? '';
      _detectedDistrict = prefs.getString(_detectedDistrictKey)?.trim() ?? '';
      _isFromDeviceLocation = prefs.getBool(_autoLocationKey) ?? false;
      notifyListeners();
    } catch (error) {
      debugPrint('Gagal memuat preferensi: $error');
    }
  }

  /// Mendeteksi lokasi dari GPS/jaringan HP dan memperbarui wilayah terdekat.
  /// Jika [silent] = `true`, deteksi hanya berjalan bila izin lokasi sudah
  /// diberikan sebelumnya (tanpa memunculkan popup izin otomatis saat startup).
  Future<DetectedLocation> detectLocationFromDevice({bool silent = false}) async {
    if (silent) {
      final granted = await DeviceLocationService.hasPermission();
      if (!granted) {
        return DetectedLocation(
          status: LocationDetectStatus.permissionDenied,
          region: _selectedRegion,
        );
      }
    }

    _detectingLocation = true;
    notifyListeners();
    try {
      final result = await DeviceLocationService.detect();
      if (result.isOk) {
        _selectedRegion = result.region;
        _detectedCity = result.cityLabel;
        _detectedDistrict = result.districtLabel;
        _accuracyMeters = result.accuracyMeters;
        _isFromDeviceLocation = true;
        await _saveString(_regionKey, _selectedRegion);
        await _saveString(_detectedCityKey, _detectedCity);
        await _saveString(_detectedDistrictKey, _detectedDistrict);
        await _saveBool(_autoLocationKey, true);
      }
      return result;
    } finally {
      _detectingLocation = false;
      notifyListeners();
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
    await _saveString(_themeKey, mode.name);
  }

  Future<void> setTextScale(TextScalePreset preset) async {
    if (_textScale == preset) return;
    _textScale = preset;
    notifyListeners();
    await _saveString(_textScaleKey, preset.name);
  }

  Future<void> setSelectedRegion(String region) async {
    final clean = region.trim();
    if (clean.isEmpty) return;
    _selectedRegion = clean;
    _detectedCity = '';
    _detectedDistrict = '';
    _accuracyMeters = null;
    _isFromDeviceLocation = false;
    notifyListeners();
    await _saveString(_regionKey, clean);
    await _saveString(_detectedCityKey, '');
    await _saveString(_detectedDistrictKey, '');
    await _saveBool(_autoLocationKey, false);
  }

  Future<void> _saveString(String key, String value) async {
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setString(key, value);
    } catch (error) {
      debugPrint('Gagal menyimpan preferensi ($key): $error');
    }
  }

  Future<void> _saveBool(String key, bool value) async {
    try {
      final prefs = _prefs ??= await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (error) {
      debugPrint('Gagal menyimpan preferensi ($key): $error');
    }
  }
}

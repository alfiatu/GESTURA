import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/core/community/community_info.dart';
import 'package:gestura/core/location/device_location_service.dart';
import 'package:gestura/core/preferences/app_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('AppPreferences', () {
    test('menyimpan dan memuat ulang tema, skala huruf, dan wilayah', () async {
      final prefs = await SharedPreferences.getInstance();
      final first = AppPreferences.forTesting(prefs);
      await first.initialize();
      await first.setThemeMode(ThemeMode.dark);
      await first.setTextScale(TextScalePreset.large);
      await first.setSelectedRegion('Surabaya');

      final second = AppPreferences.forTesting(prefs);
      await second.initialize();
      expect(second.themeMode, ThemeMode.dark);
      expect(second.textScale, TextScalePreset.large);
      expect(second.selectedRegion, 'Surabaya');
    });
  });

  group('communityPostsForRegion', () {
    test('menampilkan info wilayah terpilih paling atas lalu Nasional', () {
      final posts = communityPostsForRegion('Malang');
      expect(posts, isNotEmpty);
      expect(posts.first.region, 'Malang');
      expect(posts.any((p) => p.region == 'Nasional'), isTrue);
      expect(posts.any((p) => p.region == 'Jakarta'), isFalse);
    });

    test('wilayah Nasional hanya mengembalikan post Nasional', () {
      final posts = communityPostsForRegion('Nasional');
      expect(posts, isNotEmpty);
      expect(posts.every((p) => p.region == 'Nasional'), isTrue);
    });
  });

  group('DeviceLocationService', () {
    test('memetakan nama kecamatan/kota dari Geocoder ke wilayah terdekat', () {
      final malang = DeviceLocationService.resolveNearestRegion(
        district: 'Lowokwaru',
        city: 'Kota Batu',
        adminArea: 'Jawa Timur',
      );
      expect(malang.region, 'Malang');
      expect(malang.cityLabel, 'Kota Batu');

      final sby = DeviceLocationService.resolveNearestRegion(
        city: 'Kabupaten Sidoarjo',
        adminArea: 'Jawa Timur',
      );
      expect(sby.region, 'Surabaya');
    });

    test('memetakan koordinat GPS HP ke wilayah terdekat saat nama kosong', () {
      final yogya = DeviceLocationService.resolveNearestRegion(
        latitude: -7.8014,
        longitude: 110.3648,
      );
      expect(yogya.region, 'Yogyakarta');

      final luarJawa = DeviceLocationService.resolveNearestRegion(
        city: 'Makassar',
        latitude: -5.1477,
        longitude: 119.4327,
      );
      expect(luarJawa.region, 'Nasional');
      expect(luarJawa.cityLabel, 'Makassar');
    });
  });
}

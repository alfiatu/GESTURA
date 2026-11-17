import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/core/recognition/sign_classifier.dart';
import 'package:gestura/core/vision/hand_landmark_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Membuat 21 titik tangan sintetis; [offset] menggeser seluruh tangan dan
/// [scale] memperbesar/memperkecilnya tanpa mengubah bentuk.
List<HandLandmark> hand({double offset = 0, double scale = 1}) {
  return List<HandLandmark>.generate(21, (index) {
    // Bentuk sembarang yang deterministik tapi berbeda antar titik.
    final x = (index % 5) * 0.02 * scale + offset;
    final y = (index ~/ 5) * 0.03 * scale + offset;
    final z = (index % 3) * 0.01 * scale;
    return HandLandmark(x: x, y: y, z: z);
  });
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('handFeatures', () {
    test('menghasilkan 63 angka untuk 21 titik', () {
      expect(handFeatures(hand()), hasLength(63));
    });

    test('tidak berubah saat tangan digeser', () {
      final a = handFeatures(hand());
      final b = handFeatures(hand(offset: 0.3));
      for (var i = 0; i < a.length; i++) {
        expect(b[i], closeTo(a[i], 1e-9));
      }
    });

    test('tidak berubah saat tangan diperbesar', () {
      final a = handFeatures(hand());
      final b = handFeatures(hand(scale: 2.5));
      for (var i = 0; i < a.length; i++) {
        expect(b[i], closeTo(a[i], 1e-9));
      }
    });

    test('menolak jumlah titik yang salah', () {
      expect(() => handFeatures(const []), throwsArgumentError);
    });
  });

  group('LocalSampleClassifier', () {
    test('belum siap sebelum ada sampel', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      expect(classifier.isReady, isFalse);
      expect(classifier.classify(hand()), isNull);
    });

    test('mengenali huruf yang sudah dilatih', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      await classifier.addSample('A', hand());

      final prediction = classifier.classify(hand());
      expect(prediction, isNotNull);
      expect(prediction!.label, 'A');
      expect(prediction.confidence, inInclusiveRange(0, 99));
      expect(classifier.sampleCounts['A'], 1);
      expect(classifier.totalSamples, 1);
    });

    test('menolak bentuk yang jauh dari semua sampel', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      await classifier.addSample('A', hand());

      final different = List<HandLandmark>.generate(
        21,
        (index) => HandLandmark(
          x: index * 0.05,
          y: index.isEven ? 0.9 : 0.1,
          z: index * 0.02,
        ),
      );
      expect(classifier.classify(different), isNull);
    });

    test('sampel bertahan setelah dimuat ulang', () async {
      final preferences = await SharedPreferences.getInstance();
      final first = LocalSampleClassifier(preferences: preferences);
      await first.load();
      await first.addSample('B', hand());

      final second = LocalSampleClassifier(preferences: preferences);
      await second.load();
      expect(second.totalSamples, 1);
      expect(second.classify(hand())?.label, 'B');
    });

    test('clearSamples mengosongkan penyimpanan', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      await classifier.addSample('C', hand());
      await classifier.clearSamples();
      expect(classifier.totalSamples, 0);
      expect(classifier.isReady, isFalse);
    });
  });
}

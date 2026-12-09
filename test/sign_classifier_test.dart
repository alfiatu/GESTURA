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

    test('sampel bertahan setelah dimuat ulang dan bisa ditambah lagi', () async {
      final preferences = await SharedPreferences.getInstance();
      final first = LocalSampleClassifier(preferences: preferences);
      await first.load();
      await first.addSample('B', hand());

      final second = LocalSampleClassifier(preferences: preferences);
      await second.load();
      expect(second.totalSamples, 1);
      expect(second.classify(hand())?.label, 'B');

      // Regresi: daftar yang dimuat dari JSON harus growable agar addSample tidak crash.
      await second.addSample('B', hand(offset: 0.1));
      expect(second.sampleCounts['B'], 2);
    });

    test('removeSamplesFor hanya menghapus huruf yang dipilih', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      await classifier.addSample('A', hand());
      await classifier.addSample('B', hand(scale: 1.5));

      await classifier.removeSamplesFor('A');

      expect(classifier.sampleCounts['A'], isNull);
      expect(classifier.sampleCounts['B'], 1);
      expect(classifier.totalSamples, 1);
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

    test('multiHandFeatures menghasilkan 126 angka untuk 1 atau 2 tangan', () {
      final single = multiHandFeatures([hand()]);
      final two = multiHandFeatures([hand(), hand(offset: 0.35)]);
      expect(single, hasLength(126));
      expect(two, hasLength(126));
      // 1 tangan memadkan 63 elemen terakhir menjadi 0.
      expect(single.sublist(63).every((v) => v == 0.0), isTrue);
      // Urutan 2 tangan invarian terhadap urutan input.
      final reversed = multiHandFeatures([hand(offset: 0.35), hand()]);
      for (var i = 0; i < two.length; i++) {
        expect(reversed[i], closeTo(two[i], 1e-9));
      }
    });

    test('classifyHands membedakan sampel 1 tangan dan 2 tangan', () async {
      final classifier = LocalSampleClassifier(
        preferences: await SharedPreferences.getInstance(),
      );
      await classifier.load();
      final left = hand(offset: 0.1);
      final right = hand(offset: 0.6);

      await classifier.addHandsSample('C', [left]);
      await classifier.addHandsSample('A', [left, right]);

      expect(classifier.classifyHands([left])?.label, 'C');
      expect(classifier.classifyHands([right, left])?.label, 'A');
    });
  });

  group('MotionSampleClassifier', () {
    List<List<List<HandLandmark>>> movingClip({required bool reverse}) {
      return List.generate(10, (i) {
        final t = reverse ? (9 - i) : i;
        return [hand(offset: 0.1 + t * 0.04)];
      });
    }

    test('clipMotionSpan membedakan tangan diam dan bergerak', () {
      final still = List.generate(8, (_) => [hand(offset: 0.2)]);
      final moved = movingClip(reverse: false);

      expect(clipMotionSpan(still), closeTo(0.0, 1e-6));
      expect(clipMotionSpan(moved), greaterThan(1.0));
    });

    test('mengenali gerakan seperti J dan kata kustom serta bertahan setelah muat ulang', () async {
      final prefs = await SharedPreferences.getInstance();
      final first = MotionSampleClassifier(preferences: prefs);
      await first.load();
      await first.addMotionSample('J', movingClip(reverse: false));
      await first.addMotionSample('Terima Kasih', movingClip(reverse: true));

      final second = MotionSampleClassifier(preferences: prefs);
      await second.load();
      expect(second.totalSamples, 2);

      final jPred = second.classifyMotion(movingClip(reverse: false));
      expect(jPred?.label, 'J');
      expect(jPred?.isMotion, isTrue);

      final wordPred = second.classifyMotion(movingClip(reverse: true));
      expect(wordPred?.label, 'Terima Kasih');
      expect(wordPred?.isMotion, isTrue);
    });
  });
}

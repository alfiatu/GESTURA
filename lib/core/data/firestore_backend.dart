import 'package:cloud_firestore/cloud_firestore.dart';

import '../../models.dart';
import 'app_data_backend.dart';

/// Penyimpanan Firestore:
/// - `words/{id}` dibaca semua orang (tamu butuh kamus tanpa akun).
/// - `users/{uid}/favorites/{wordId}` dan `users/{uid}/history/{autoId}`
///   hanya boleh dibaca/ditulis pemiliknya lewat security rules.
class FirestoreBackend implements AppDataBackend {
  FirestoreBackend({FirebaseFirestore? firestore})
    : _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _words =>
      _db.collection('words');

  @override
  Stream<List<Word>> watchWords() {
    return _words.snapshots().map(
      (snapshot) => [
        for (final doc in snapshot.docs) _wordFrom(doc.id, doc.data()),
      ],
    );
  }

  @override
  Future<void> createWord(Word word) async {
    await _guard(
      () => _words.add({
        'word': word.word,
        'category': word.category,
        'meaning': word.meaning,
        'example': word.example,
        'howTo': word.howTo,
        'imageUrl': word.imageUrl,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  @override
  Future<void> updateWord(Word word) async {
    await _guard(
      () => _words.doc(word.id).set({
        'word': word.word,
        'category': word.category,
        'meaning': word.meaning,
        'example': word.example,
        'howTo': word.howTo,
        'imageUrl': word.imageUrl,
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)),
    );
  }

  @override
  Future<void> deleteWord(String id) async {
    await _guard(() => _words.doc(id).delete());
  }

  @override
  Future<int> seedWords(
    List<Word> words, {
    bool pruneUnimagedLegacy = false,
  }) async {
    try {
      final existing = await _words.get();
      final existingDocs = <String, Map<String, dynamic>>{
        for (final doc in existing.docs) doc.id: doc.data(),
      };
      final targetIds = {for (final w in words) w.id};

      final toWrite = words.where((word) {
        final data = existingDocs[word.id];
        if (data == null) return true;
        final currentImg = (data['imageUrl'] as String? ?? '').trim();
        return currentImg.isEmpty && word.imageUrl.isNotEmpty;
      }).toList();

      final toDeleteIds = <String>[];
      if (pruneUnimagedLegacy) {
        for (final entry in existingDocs.entries) {
          final id = entry.key;
          final isLegacySeed =
              id.startsWith('letter_') || id.startsWith('word_');
          final currentImg = (entry.value['imageUrl'] as String? ?? '').trim();
          if (isLegacySeed && !targetIds.contains(id) && currentImg.isEmpty) {
            toDeleteIds.add(id);
          }
        }
      }

      if (toWrite.isEmpty && toDeleteIds.isEmpty) return 0;

      var written = 0;
      for (var start = 0; start < toWrite.length; start += 400) {
        final chunk = toWrite.skip(start).take(400);
        final batch = _db.batch();
        for (final word in chunk) {
          final isNew = !existingDocs.containsKey(word.id);
          batch.set(
            _words.doc(word.id),
            {
              'word': word.word,
              'category': word.category,
              'meaning': word.meaning,
              'example': word.example,
              'howTo': word.howTo,
              'imageUrl': word.imageUrl,
              if (isNew) 'createdAt': FieldValue.serverTimestamp(),
              'updatedAt': FieldValue.serverTimestamp(),
            },
            SetOptions(merge: true),
          );
          written++;
        }
        await batch.commit();
      }

      for (var start = 0; start < toDeleteIds.length; start += 400) {
        final chunk = toDeleteIds.skip(start).take(400);
        final batch = _db.batch();
        for (final id in chunk) {
          batch.delete(_words.doc(id));
        }
        await batch.commit();
      }
      return written;
    } catch (error) {
      throw _error(error);
    }
  }

  @override
  Stream<Set<String>> watchFavorites(String uid) {
    return _userDoc(uid)
        .collection('favorites')
        .snapshots()
        .map((snapshot) => {for (final doc in snapshot.docs) doc.id});
  }

  @override
  Future<void> setFavorite(String uid, String wordId, bool favorite) async {
    final reference = _userDoc(uid).collection('favorites').doc(wordId);
    await _guard(() {
      if (!favorite) return reference.delete();
      return reference.set({
        'wordId': wordId,
        'addedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  @override
  Stream<List<HistoryEntry>> watchHistory(String uid) {
    return _userDoc(uid)
        .collection('history')
        .orderBy('time', descending: true)
        .limit(200)
        .snapshots()
        .map(
          (snapshot) => [
            for (final doc in snapshot.docs) _historyFrom(doc.id, doc.data()),
          ],
        );
  }

  @override
  Future<void> addHistory(
    String uid, {
    required String word,
    required int confidence,
    required DateTime time,
  }) async {
    await _guard(
      () => _userDoc(uid).collection('history').add({
        'word': word,
        'confidence': confidence,
        'time': Timestamp.fromDate(time),
        'createdAt': FieldValue.serverTimestamp(),
      }),
    );
  }

  @override
  Future<void> deleteHistory(String uid, String entryId) async {
    await _guard(
      () => _userDoc(uid).collection('history').doc(entryId).delete(),
    );
  }

  @override
  Future<void> clearHistory(String uid) async {
    try {
      final snapshot = await _userDoc(uid).collection('history').get();
      var batch = _db.batch();
      var count = 0;
      for (final doc in snapshot.docs) {
        batch.delete(doc.reference);
        count++;
        if (count == 400) {
          await batch.commit();
          batch = _db.batch();
          count = 0;
        }
      }
      if (count > 0) await batch.commit();
    } catch (error) {
      throw _error(error);
    }
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);

  Word _wordFrom(String id, Map<String, dynamic> data) {
    String text(String key) => (data[key] as String?)?.trim() ?? '';
    return Word(
      id: id,
      word: text('word'),
      category: text('category').isEmpty ? 'Lainnya' : text('category'),
      meaning: text('meaning'),
      example: text('example'),
      howTo: text('howTo'),
      imageUrl: text('imageUrl'),
    );
  }

  HistoryEntry _historyFrom(String id, Map<String, dynamic> data) {
    final timestamp = data['time'];
    return HistoryEntry(
      id: id,
      word: (data['word'] as String?) ?? '—',
      confidence: (data['confidence'] as num?)?.toInt() ?? 0,
      time: timestamp is Timestamp ? timestamp.toDate() : DateTime.now(),
    );
  }

  Future<void> _guard(Future<Object?> Function() action) async {
    try {
      await action();
    } catch (error) {
      throw _error(error);
    }
  }

  AppDataException _error(Object error) {
    if (error is FirebaseException) {
      return AppDataException(switch (error.code) {
        'permission-denied' =>
          'Akses ditolak. Pastikan akunmu punya izin untuk tindakan ini.',
        'unavailable' => 'Tidak ada koneksi ke server. Coba lagi.',
        'not-found' => 'Data sudah tidak ada di server.',
        'failed-precondition' => 'Server belum siap. Coba lagi sebentar.',
        _ => 'Gagal menyimpan data: ${error.message ?? error.code}',
      });
    }
    return const AppDataException(
      'Gagal menghubungi server. Periksa koneksi internet.',
    );
  }
}

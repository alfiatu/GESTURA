import '../../models.dart';

/// Kontrak penyimpanan data aplikasi.
///
/// Implementasi Firestore dipakai di Android, sedangkan mode lokal memakai
/// memori + [kSeedWords]. Layar hanya berbicara dengan `AppData`, jadi
/// penambahan backend lain tidak mengubah UI.
abstract class AppDataBackend {
  Stream<List<Word>> watchWords();

  Future<void> createWord(Word word);

  Future<void> updateWord(Word word);

  Future<void> deleteWord(String id);

  /// Menulis/menyinkronkan kata bawaan bergambar. Mengembalikan jumlah yang ditulis.
  Future<int> seedWords(
    List<Word> words, {
    bool pruneUnimagedLegacy = false,
  });

  Stream<Set<String>> watchFavorites(String uid);

  Future<void> setFavorite(String uid, String wordId, bool favorite);

  Stream<List<HistoryEntry>> watchHistory(String uid);

  Future<void> addHistory(
    String uid, {
    required String word,
    required int confidence,
    required DateTime time,
  });

  Future<void> deleteHistory(String uid, String entryId);

  Future<void> clearHistory(String uid);
}

/// Kesalahan data yang pesannya aman ditampilkan langsung ke pengguna.
class AppDataException implements Exception {
  const AppDataException(this.message);
  final String message;

  @override
  String toString() => message;
}

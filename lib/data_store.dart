import 'package:flutter/foundation.dart';

import 'models.dart';

/// Penyimpanan data sementara (di memori) yang dipakai semua layar.
///
/// Data hilang saat aplikasi ditutup. Untuk data permanen, ganti isi class
/// ini dengan database (mis. sqflite / Firebase) tanpa mengubah layar.
class AppData extends ChangeNotifier {
  AppData._();
  static final AppData instance = AppData._();

  static const categories = ['Sapaan', 'Kata Kerja', 'Angka'];

  int _nextId = 100;

  final List<Word> _words = [
    const Word(
      id: 1,
      word: 'Makan',
      category: 'Kata Kerja',
      meaning:
          'Memasukkan makanan ke dalam mulut lalu mengunyah dan menelannya.',
      example: 'Saya mau makan nasi.',
      howTo: 'Tangan membentuk huruf O, lalu arahkan ke mulut secara berulang.',
    ),
    const Word(
      id: 2,
      word: 'Minum',
      category: 'Kata Kerja',
      meaning: 'Memasukkan cairan ke dalam mulut lalu menelannya.',
      example: 'Saya mau minum air putih.',
      howTo:
          'Membentuk tangan seperti memegang gelas lalu didekatkan ke mulut.',
    ),
    const Word(
      id: 3,
      word: 'Terima Kasih',
      category: 'Sapaan',
      meaning: 'Ungkapan rasa syukur atau penghargaan kepada orang lain.',
      example: 'Terima kasih atas bantuannya.',
      howTo: 'Menempelkan ujung jari ke dagu lalu digerakkan ke depan.',
    ),
    const Word(
      id: 4,
      word: 'Selamat Pagi',
      category: 'Sapaan',
      meaning: 'Salam yang diucapkan pada pagi hari.',
      example: 'Selamat pagi, Bu!',
    ),
    const Word(
      id: 5,
      word: 'Tolong',
      category: 'Kata Kerja',
      meaning: 'Meminta bantuan kepada orang lain.',
      example: 'Tolong ambilkan buku itu.',
    ),
    const Word(
      id: 6,
      word: 'Satu',
      category: 'Angka',
      meaning: 'Bilangan asli pertama.',
      example: 'Saya punya satu kakak.',
    ),
    const Word(
      id: 7,
      word: 'Maaf',
      category: 'Sapaan',
      meaning: 'Ungkapan permintaan maaf atas kesalahan.',
      example: 'Maaf, saya terlambat.',
      howTo: 'Menggosokkan kedua telapak tangan atau memutar kepalan tangan di dada.',
    ),
  ];

  final List<HistoryEntry> _history = [
    HistoryEntry(
      id: 1,
      word: 'TERIMA KASIH',
      confidence: 92,
      time: DateTime(2026, 10, 17, 18, 8),
    ),
    HistoryEntry(
      id: 2,
      word: 'MAKAN',
      confidence: 88,
      time: DateTime(2026, 10, 17, 17, 52),
    ),
    HistoryEntry(
      id: 3,
      word: 'SELAMAT PAGI',
      confidence: 95,
      time: DateTime(2026, 10, 16, 9, 14),
    ),
    HistoryEntry(
      id: 4,
      word: 'TOLONG',
      confidence: 81,
      time: DateTime(2026, 10, 15, 20, 31),
    ),
    HistoryEntry(
      id: 5,
      word: 'MINUM',
      confidence: 90,
      time: DateTime(2026, 10, 15, 20, 5),
    ),
    HistoryEntry(
      id: 6,
      word: 'MAAF',
      confidence: 77,
      time: DateTime(2026, 10, 14, 11, 47),
    ),
  ];

  // Menyimpan ID kata yang difavoritkan (menggunakan Set agar unik dan cepat dicari)
  final Set<int> _favoriteIds = {};

  // ---- Kosakata ----
  List<Word> get words => List.unmodifiable(_words);

  Word? findWord(String query) {
    final q = query.trim().toLowerCase();
    for (final w in _words) {
      if (w.word.toLowerCase() == q) return w;
    }
    return null;
  }

  void addWord({
    required String word,
    required String meaning,
    required String category,
  }) {
    _words.add(
      Word(
        id: _nextId++,
        word: word.trim(),
        category: category,
        meaning: meaning.trim(),
      ),
    );
    notifyListeners();
  }

  void updateWord(Word updated) {
    final i = _words.indexWhere((w) => w.id == updated.id);
    if (i == -1) return;
    _words[i] = updated;
    notifyListeners();
  }

  void deleteWord(int id) {
    _words.removeWhere((w) => w.id == id);
    _favoriteIds.remove(id); // Hapus juga dari favorit jika kosakatanya dihapus
    notifyListeners();
  }

  // ---- Favorit (BARU) ----
  List<Word> get favorites {
    return _words.where((w) => _favoriteIds.contains(w.id)).toList();
  }

  bool isFavorite(int id) {
    return _favoriteIds.contains(id);
  }

  void toggleFavorite(int id) {
    if (_favoriteIds.contains(id)) {
      _favoriteIds.remove(id);
    } else {
      _favoriteIds.add(id);
    }
    notifyListeners();
  }

  // ---- Riwayat ----
  List<HistoryEntry> get history => List.unmodifiable(_history);

  void addHistory(RecognitionResult r) {
    _history.insert(
      0,
      HistoryEntry(
        id: _nextId++,
        word: r.word,
        confidence: r.confidence,
        time: r.time,
      ),
    );
    notifyListeners();
  }

  void removeHistory(int id) {
    _history.removeWhere((h) => h.id == id);
    notifyListeners();
  }

  void clearHistory() {
    _history.clear();
    notifyListeners();
  }
}

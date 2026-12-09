/// Satu kosakata Bisindo di kamus.
///
/// [id] berupa String karena Firestore memakai ID dokumen, bukan nomor urut.
class Word {
  final String id;
  final String word;
  final String category;
  final String meaning;
  final String example;
  final String howTo;

  /// URL atau path asset gambar isyarat (hanya gambar, bukan video; diisi admin).
  final String imageUrl;

  const Word({
    required this.id,
    required this.word,
    required this.category,
    required this.meaning,
    this.example = '',
    this.howTo = '',
    this.imageUrl = '',
  });

  bool get hasImage => imageUrl.trim().isNotEmpty;

  Word copyWith({
    String? word,
    String? category,
    String? meaning,
    String? example,
    String? howTo,
    String? imageUrl,
  }) {
    return Word(
      id: id,
      word: word ?? this.word,
      category: category ?? this.category,
      meaning: meaning ?? this.meaning,
      example: example ?? this.example,
      howTo: howTo ?? this.howTo,
      imageUrl: imageUrl ?? this.imageUrl,
    );
  }
}

/// Satu baris riwayat terjemahan.
class HistoryEntry {
  final String id;
  final String word;
  final int confidence; // 0-100
  final DateTime time;

  const HistoryEntry({
    required this.id,
    required this.word,
    required this.confidence,
    required this.time,
  });
}

/// Hasil pengenalan isyarat dari kamera.
class RecognitionResult {
  final String word;
  final int confidence; // 0-100
  final List<MapEntry<String, int>> alternatives;
  final DateTime time;

  const RecognitionResult({
    required this.word,
    required this.confidence,
    required this.alternatives,
    required this.time,
  });
}

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Contoh: `17 Okt 2026, 18:08` (ubah [separator] untuk gaya lain).
String formatDateTime(DateTime t, {String separator = ', '}) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.day} ${_months[t.month - 1]} ${t.year}$separator${two(t.hour)}:${two(t.minute)}';
}

/// Satu kosakata Bisindo di kamus.
class Word {
  final int id;
  final String word;
  final String category;
  final String meaning;
  final String example;
  final String howTo;

  const Word({
    required this.id,
    required this.word,
    required this.category,
    required this.meaning,
    this.example = '',
    this.howTo = '',
  });

  Word copyWith({
    String? word,
    String? category,
    String? meaning,
    String? example,
    String? howTo,
  }) {
    return Word(
      id: id,
      word: word ?? this.word,
      category: category ?? this.category,
      meaning: meaning ?? this.meaning,
      example: example ?? this.example,
      howTo: howTo ?? this.howTo,
    );
  }
}

/// Satu baris riwayat terjemahan.
class HistoryEntry {
  final int id;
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

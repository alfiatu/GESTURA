import '../../models.dart';

/// Satu langkah isyarat hasil pemecahan teks menjadi urutan peragaan.
///
/// Bisa berupa kosakata/frasa utuh dari kamus ([isFingerspelled] = `false`),
/// atau satu huruf hasil ejaan jari untuk kata yang belum ada di kamus
/// ([isFingerspelled] = `true`, disertai [sourceWord] kata asalnya).
class SignStep {
  const SignStep({
    required this.displayLabel,
    required this.isFingerspelled,
    this.word,
    this.sourceWord,
    this.letterIndex = 0,
    this.letterCount = 1,
  });

  /// Teks utama yang ditampilkan pada kartu (kata, frasa, atau huruf A–Z).
  final String displayLabel;

  /// `true` jika langkah ini merupakan ejaan jari dari kata yang belum
  /// tersedia di kamus.
  final bool isFingerspelled;

  /// Entri kamus yang cocok (bisa kata utuh atau entri huruf A–Z).
  final Word? word;

  /// Kata asal saat [isFingerspelled] bernilai `true` (misalnya `"Budi"`).
  final String? sourceWord;

  /// Urutan huruf dalam kata yang dieja (mulai dari 0).
  final int letterIndex;

  /// Jumlah total huruf yang dieja pada kata tersebut.
  final int letterCount;

  String get meaning =>
      word?.meaning ??
      (isFingerspelled
          ? 'Ejaan jari huruf $displayLabel untuk kata "$sourceWord".'
          : '');

  String get howTo => word?.howTo ?? '';

  String get imageUrl => word?.imageUrl ?? '';

  bool get hasImage => imageUrl.trim().isNotEmpty;

  String get category =>
      word?.category ?? (isFingerspelled ? 'Ejaan Jari' : 'Kosakata');
}

/// Hasil pemecahan kalimat teks menjadi urutan langkah isyarat.
class TextToSignPlan {
  const TextToSignPlan({
    required this.query,
    required this.steps,
    required this.matchedWordCount,
    required this.spelledWordCount,
  });

  final String query;
  final List<SignStep> steps;

  /// Jumlah kata/frasa yang ditemukan langsung di kamus.
  final int matchedWordCount;

  /// Jumlah kata yang dieja huruf demi huruf karena belum ada di kamus.
  final int spelledWordCount;

  bool get isEmpty => steps.isEmpty;
}

/// Memecah teks atau kalimat menjadi urutan langkah isyarat.
///
/// Cara kerja:
/// 1. Mencocokkan frasa terpanjang lebih dulu (hingga 3 kata, mis. "Terima
///    Kasih", "Selamat Pagi").
/// 2. Bila tidak cocok sebagai frasa, mencocokkan kata tunggal di kamus.
/// 3. Bila kata belum ada di kamus (mis. nama orang atau kota), kata otomatis
///    dipecah menjadi ejaan jari A–Z (dan angka 0–9 jika tersedia) supaya
///    pengguna tetap bisa memeragakan seluruh kalimat.
TextToSignPlan buildTextToSignPlan(String input, List<Word> dictionary) {
  final cleaned = input.trim();
  if (cleaned.isEmpty) {
    return const TextToSignPlan(
      query: '',
      steps: [],
      matchedWordCount: 0,
      spelledWordCount: 0,
    );
  }

  final byLower = <String, Word>{};
  final byLetter = <String, Word>{};
  for (final w in dictionary) {
    final key = _normalizeToken(w.word);
    if (key.isEmpty) continue;
    byLower.putIfAbsent(key, () => w);
    if (key.length == 1) {
      byLetter.putIfAbsent(key.toUpperCase(), () => w);
    }
  }

  // Pisahkan token sambil membuang tanda baca di tepi.
  final rawTokens = cleaned
      .split(RegExp(r'\s+'))
      .map(_normalizeToken)
      .where((t) => t.isNotEmpty)
      .toList(growable: false);

  final steps = <SignStep>[];
  var matchedWords = 0;
  var spelledWords = 0;

  var i = 0;
  while (i < rawTokens.length) {
    Word? match;
    var span = 1;

    // Coba frasa 3 kata, lalu 2 kata, lalu 1 kata.
    final maxSpan = (rawTokens.length - i).clamp(1, 3);
    for (var len = maxSpan; len >= 1; len--) {
      final candidate = rawTokens.sublist(i, i + len).join(' ');
      final found = byLower[candidate];
      if (found != null) {
        match = found;
        span = len;
        break;
      }
    }

    if (match != null) {
      steps.add(
        SignStep(
          displayLabel: match.word,
          isFingerspelled: false,
          word: match,
        ),
      );
      matchedWords++;
      i += span;
      continue;
    }

    // Tidak ada di kamus: eja huruf demi huruf.
    final token = rawTokens[i];
    final letters = token
        .toUpperCase()
        .split('')
        .where((ch) => RegExp(r'[A-Z0-9]').hasMatch(ch))
        .toList(growable: false);
    if (letters.isNotEmpty) {
      spelledWords++;
      for (var li = 0; li < letters.length; li++) {
        final ch = letters[li];
        steps.add(
          SignStep(
            displayLabel: ch,
            isFingerspelled: true,
            word: byLetter[ch],
            sourceWord: token,
            letterIndex: li,
            letterCount: letters.length,
          ),
        );
      }
    }
    i++;
  }

  return TextToSignPlan(
    query: cleaned,
    steps: List.unmodifiable(steps),
    matchedWordCount: matchedWords,
    spelledWordCount: spelledWords,
  );
}

String _normalizeToken(String raw) {
  return raw
      .toLowerCase()
      .replaceAll(RegExp(r"[^a-z0-9\s'-]"), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}

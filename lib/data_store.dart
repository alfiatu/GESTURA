import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'core/app_messenger.dart';
import 'core/auth/auth_service.dart';
import 'core/auth/auth_user.dart';
import 'core/auth/firebase_auth_repository.dart';
import 'core/community/community_info.dart';
import 'core/data/app_data_backend.dart';
import 'core/data/firestore_backend.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/seed_words.dart';

import 'models.dart';

export 'core/data/app_data_backend.dart' show AppDataException;

/// Sumber data tunggal yang dipakai semua layar.
///
/// - **Tamu (Guest)**: hanya dapat melihat-lihat kamus dan konten umum; tidak
///   menyimpan favorit maupun riwayat.
/// - **Member / Admin**: di Android memakai Cloud Firestore (`users/{uid}`),
///   sedangkan di pratinjau lokal memakai memori. Jika terdapat data lokal
///   lama dari sesi tamu sebelumnya di `SharedPreferences`, data tersebut akan
///   dimigrasikan otomatis saat login lalu dibersihkan.
class AppData extends ChangeNotifier {
  AppData._();
  static final AppData instance = AppData._();

  /// Urutan kategori dipakai untuk filter kamus dan grafik admin.
  static const categories = [
    'Huruf',
    'Sapaan',
    'Kata Kerja',
    'Kata Tanya',
    'Perasaan',
    'Waktu',
  ];

  static const _legacyGuestFavoritesKey = 'gestura_guest_favorites_v1';
  static const _legacyGuestHistoryKey = 'gestura_guest_history_v1';
  static const _customCommunityKey = 'gestura_custom_community_v1';
  static const _maxLocalHistory = 100;

  AppDataBackend? _backend;
  StreamSubscription<List<Word>>? _wordsSub;
  StreamSubscription<Set<String>>? _favoritesSub;
  StreamSubscription<List<HistoryEntry>>? _historySub;
  bool _listeningAuth = false;
  bool _migrating = false;
  String _activeUid = '';
  int _localSeq = 0;

  final List<Word> _words = [...kSeedWords]..sort(_compareWords);
  final List<HistoryEntry> _history = [];
  final Set<String> _favoriteIds = {};
  final List<CommunityPost> _customCommunityPosts = [];

  final List<HistoryEntry> _pendingLegacyHistory = [];
  final Set<String> _pendingLegacyFavorites = {};

  bool _loadingWords = false;
  bool _remote = false;
  bool _syncedCatalogRemote = false;

  /// `true` selama kamus Firestore belum mengirim data pertama.
  bool get isLoadingWords => _loadingWords;

  /// `true` bila data disimpan di server, bukan hanya di memori.
  bool get isRemote => _remote;

  /// Menyiapkan backend sesuai platform lalu memuat data pengguna aktif.
  Future<void> initialize() async {
    await _loadLegacyGuestStorage();
    await _loadCustomCommunityPosts();

    if (!_listeningAuth) {
      authRepository.addListener(_handleAuthChanged);
      _listeningAuth = true;
    }

    final useRemote =
        FirebaseBootstrap.isReady && authRepository is FirebaseAuthRepository;
    if (!useRemote) {
      _backend = null;
      _remote = false;
      _words
        ..clear()
        ..addAll(kSeedWords)
        ..sort(_compareWords);
      _loadingWords = false;
      _syncUser(authRepository.currentUser, force: true);
      notifyListeners();
      return;
    }

    _backend = FirestoreBackend();
    _remote = true;
    _loadingWords = true;
    _watchWords();
    _syncUser(authRepository.currentUser, force: true);
    notifyListeners();
  }

  // ---- Kosakata ----

  List<Word> get words => List.unmodifiable(_words);

  Word? findWord(String query) {
    final q = query.trim().toLowerCase();
    for (final w in _words) {
      if (w.word.toLowerCase() == q) return w;
    }
    return null;
  }

  /// Pencarian cerdas lintas kata, arti, kategori, contoh, dan cara gerakan.
  List<Word> searchWords(String query, {String? category}) {
    final q = query.trim().toLowerCase();
    final filtered = <Word>[];
    for (final w in _words) {
      if (category != null && category != 'Semua' && w.category != category) {
        continue;
      }
      if (q.isEmpty) {
        filtered.add(w);
        continue;
      }
      final inWord = w.word.toLowerCase().contains(q);
      final inMeaning = w.meaning.toLowerCase().contains(q);
      final inCategory = w.category.toLowerCase().contains(q);
      final inExample = w.example.toLowerCase().contains(q);
      final inHowTo = w.howTo.toLowerCase().contains(q);
      if (inWord || inMeaning || inCategory || inExample || inHowTo) {
        filtered.add(w);
      }
    }

    if (q.isEmpty) return filtered;

    int rank(Word w) {
      final lower = w.word.toLowerCase();
      if (lower == q) return 0;
      if (lower.startsWith(q)) return 1;
      if (lower.contains(q)) return 2;
      if (w.category.toLowerCase().contains(q)) return 3;
      return 4;
    }

    filtered.sort((a, b) {
      final byRank = rank(a).compareTo(rank(b));
      if (byRank != 0) return byRank;
      return _compareWords(a, b);
    });
    return filtered;
  }

  /// Menambah kata. Hanya admin; aturan Firestore juga menolak non-admin.
  Future<void> addWord({
    required String word,
    required String meaning,
    required String category,
    String example = '',
    String howTo = '',
    String imageUrl = '',
  }) async {
    await _requireAdmin();
    final clean = word.trim();
    final entry = Word(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}',
      word: clean,
      category: category,
      meaning: meaning.trim(),
      example: example.trim(),
      howTo: howTo.trim(),
      imageUrl: imageUrl.trim(),
    );

    final backend = _backend;
    if (backend == null) {
      _words.add(entry);
      _words.sort(_compareWords);
      notifyListeners();
      return;
    }
    await backend.createWord(entry);
  }

  Future<void> updateWord(Word updated) async {
    await _requireAdmin();
    final index = _words.indexWhere((w) => w.id == updated.id);
    final backend = _backend;
    if (backend == null) {
      if (index == -1) return;
      _words[index] = updated;
      _words.sort(_compareWords);
      notifyListeners();
      return;
    }
    await backend.updateWord(updated);
  }

  Future<void> deleteWord(String id) async {
    await _requireAdmin();
    final index = _words.indexWhere((w) => w.id == id);
    if (index == -1) return;
    final removed = _words.removeAt(index);
    final wasFavorite = _favoriteIds.remove(id);
    notifyListeners();

    final backend = _backend;
    if (backend == null) return;

    try {
      await backend.deleteWord(id);
    } catch (error) {
      _words.insert(math.min(index, _words.length), removed);
      if (wasFavorite) _favoriteIds.add(id);
      notifyListeners();
      rethrow;
    }
  }

  /// Menulis kata bawaan yang belum ada di server. Hanya admin.
  Future<int> seedWords() async {
    await _requireAdmin();
    final backend = _backend;
    if (backend == null) {
      final seedById = {for (final w in kSeedWords) w.id: w};
      _words.removeWhere((w) {
        final isLegacy =
            w.id.startsWith('letter_') || w.id.startsWith('word_');
        return isLegacy && !seedById.containsKey(w.id) && !w.hasImage;
      });
      for (var i = 0; i < _words.length; i++) {
        final s = seedById[_words[i].id];
        if (s != null && !_words[i].hasImage) {
          _words[i] = _words[i].copyWith(imageUrl: s.imageUrl);
        }
      }
      final existing = {for (final w in _words) w.id};
      final missing = kSeedWords.where((w) => !existing.contains(w.id));
      _words.addAll(missing);
      _words.sort(_compareWords);
      notifyListeners();
      return missing.length;
    }
    return backend.seedWords(kSeedWords, pruneUnimagedLegacy: true);
  }

  // ---- Info & Berita Komunitas Tuli (ubah khusus Admin) ----

  /// Daftar seluruh berita/info komunitas untuk [region] (terbaru buatan admin
  /// muncul paling atas, diikuti kurasi wilayah terpilih lalu Nasional).
  List<CommunityPost> communityPostsFor(String region) {
    final all = [..._customCommunityPosts, ...kCommunityPosts];
    final local = all
        .where((p) => p.region.toLowerCase() == region.toLowerCase())
        .toList();
    if (region.toLowerCase() == 'nasional') {
      return List.unmodifiable(local);
    }
    final national = all
        .where((p) => p.region.toLowerCase() == 'nasional')
        .toList();
    return List.unmodifiable([...local, ...national]);
  }

  List<CommunityPost> get allCommunityPosts =>
      List.unmodifiable([..._customCommunityPosts, ...kCommunityPosts]);

  bool isCustomCommunityPost(String id) =>
      _customCommunityPosts.any((p) => p.id == id);

  /// Menambahkan berita/info komunitas baru. Khusus Admin.
  Future<void> addCommunityPost({
    required String title,
    required CommunityCategory category,
    required String region,
    required String location,
    required String summary,
    required String body,
    String contactHint = '',
  }) async {
    await _requireAdmin();
    final paragraphs = body
        .split(RegExp(r'\n\s*\n|\n'))
        .map((line) => line.trim())
        .where((line) => line.isNotEmpty)
        .toList(growable: false);

    final post = CommunityPost(
      id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
      title: title.trim(),
      category: category,
      region: region,
      location: location.trim().isEmpty ? region : location.trim(),
      dateLabel: 'Terbaru',
      summary: summary.trim(),
      paragraphs: paragraphs.isEmpty ? [summary.trim()] : paragraphs,
      contactHint: contactHint.trim().isEmpty
          ? 'Informasi ditambahkan oleh admin Gestura.'
          : contactHint.trim(),
    );
    _customCommunityPosts.insert(0, post);
    notifyListeners();
    await _persistCustomCommunityPosts();
  }

  /// Menghapus berita/info buatan admin. Khusus Admin.
  Future<void> deleteCommunityPost(String id) async {
    await _requireAdmin();
    final before = _customCommunityPosts.length;
    _customCommunityPosts.removeWhere((p) => p.id == id);
    if (_customCommunityPosts.length == before) return;
    notifyListeners();
    await _persistCustomCommunityPosts();
  }

  Future<void> _loadCustomCommunityPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_customCommunityKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      _customCommunityPosts.clear();
      for (final item in decoded) {
        if (item is! Map<String, dynamic>) continue;
        final id = item['id'] as String?;
        final title = item['title'] as String?;
        final region = item['region'] as String?;
        final summary = item['summary'] as String?;
        if (id == null || title == null || region == null || summary == null) {
          continue;
        }
        final catName = item['category'] as String?;
        final category = CommunityCategory.values.firstWhere(
          (c) => c.name == catName,
          orElse: () => CommunityCategory.berita,
        );
        final rawParagraphs = item['paragraphs'];
        final paragraphs = rawParagraphs is List
            ? rawParagraphs.whereType<String>().toList(growable: false)
            : <String>[summary];
        _customCommunityPosts.add(
          CommunityPost(
            id: id,
            title: title,
            category: category,
            region: region,
            location: (item['location'] as String?) ?? region,
            dateLabel: (item['dateLabel'] as String?) ?? 'Terbaru',
            summary: summary,
            paragraphs: paragraphs,
            contactHint: (item['contactHint'] as String?) ?? '',
          ),
        );
      }
    } catch (error) {
      debugPrint('Gagal memuat info komunitas tersimpan: $error');
    }
  }

  Future<void> _persistCustomCommunityPosts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode([
        for (final p in _customCommunityPosts)
          {
            'id': p.id,
            'title': p.title,
            'category': p.category.name,
            'region': p.region,
            'location': p.location,
            'dateLabel': p.dateLabel,
            'summary': p.summary,
            'paragraphs': p.paragraphs,
            'contactHint': p.contactHint,
          },
      ]);
      await prefs.setString(_customCommunityKey, encoded);
    } catch (error) {
      debugPrint('Gagal menyimpan info komunitas: $error');
    }
  }

  // ---- Favorit ----

  List<Word> get favorites {
    if (authRepository.currentUser.isGuest) return const [];
    return _words.where((w) => _favoriteIds.contains(w.id)).toList();
  }

  bool isFavorite(String id) {
    if (authRepository.currentUser.isGuest) return false;
    return _favoriteIds.contains(id);
  }

  /// Favorit khusus member/admin; tamu hanya dapat melihat-lihat.
  Future<void> toggleFavorite(String id) async {
    final user = authRepository.currentUser;
    if (user.isGuest) {
      throw const AppDataException(
        'Masuk sebagai member untuk menyimpan kosakata favorit.',
      );
    }

    final add = !_favoriteIds.contains(id);
    if (add) {
      _favoriteIds.add(id);
    } else {
      _favoriteIds.remove(id);
    }
    notifyListeners();

    final backend = _backend;
    if (backend == null) return;

    try {
      await backend.setFavorite(user.id, id, add);
    } catch (error) {
      if (add) {
        _favoriteIds.remove(id);
      } else {
        _favoriteIds.add(id);
      }
      notifyListeners();
      rethrow;
    }
  }

  // ---- Riwayat ----

  List<HistoryEntry> get history {
    if (authRepository.currentUser.isGuest) return const [];
    return List.unmodifiable(_history);
  }

  /// Menyimpan hasil terjemahan. Khusus member/admin; tamu tidak menyimpan.
  Future<bool> addHistory(RecognitionResult result) async {
    final user = authRepository.currentUser;
    if (user.isGuest) return false;

    final backend = _backend;
    if (backend == null) {
      _insertLocalHistory(result);
      return true;
    }

    try {
      await backend.addHistory(
        user.id,
        word: result.word,
        confidence: result.confidence,
        time: result.time,
      );
      return true;
    } catch (error) {
      showAppMessage(_messageFor(error));
      return false;
    }
  }

  Future<void> removeHistory(String id) async {
    final user = authRepository.currentUser;
    if (user.isGuest) return;

    final index = _history.indexWhere((h) => h.id == id);
    if (index == -1) return;
    final removed = _history.removeAt(index);
    notifyListeners();

    final backend = _backend;
    if (backend == null) return;

    try {
      await backend.deleteHistory(user.id, id);
    } catch (error) {
      _history.insert(math.min(index, _history.length), removed);
      notifyListeners();
      rethrow;
    }
  }

  Future<void> clearHistory() async {
    final user = authRepository.currentUser;
    if (user.isGuest || _history.isEmpty) return;

    final removed = List<HistoryEntry>.of(_history);
    _history.clear();
    notifyListeners();

    final backend = _backend;
    if (backend == null) return;

    try {
      await backend.clearHistory(user.id);
    } catch (error) {
      _history.addAll(removed);
      _sortHistory();
      notifyListeners();
      rethrow;
    }
  }

  // ---- Internals ----

  void _insertLocalHistory(RecognitionResult result) {
    final entry = HistoryEntry(
      id: 'local_${DateTime.now().microsecondsSinceEpoch}_${_localSeq++}',
      word: result.word,
      confidence: result.confidence,
      time: result.time,
    );
    _history.insert(0, entry);
    _sortHistory();
    if (_history.length > _maxLocalHistory) {
      _history.removeRange(_maxLocalHistory, _history.length);
    }
    notifyListeners();
  }

  /// Membaca data favorit/riwayat lokal lama (jika ada dari versi sebelumnya)
  /// agar dapat dimigrasikan otomatis ketika pengguna masuk.
  Future<void> _loadLegacyGuestStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final favs = prefs.getStringList(_legacyGuestFavoritesKey);
      if (favs != null) {
        _pendingLegacyFavorites
          ..clear()
          ..addAll(favs);
      }
      final rawHistory = prefs.getString(_legacyGuestHistoryKey);
      if (rawHistory != null && rawHistory.isNotEmpty) {
        final decoded = jsonDecode(rawHistory);
        if (decoded is List) {
          _pendingLegacyHistory.clear();
          for (final item in decoded) {
            if (item is! Map<String, dynamic>) continue;
            final id = item['id'] as String?;
            final word = item['word'] as String?;
            final confidence = (item['confidence'] as num?)?.toInt() ?? 0;
            final millis = (item['time'] as num?)?.toInt();
            if (id == null || word == null || millis == null) continue;
            _pendingLegacyHistory.add(
              HistoryEntry(
                id: id,
                word: word,
                confidence: confidence,
                time: DateTime.fromMillisecondsSinceEpoch(millis),
              ),
            );
          }
        }
      }
    } catch (error) {
      debugPrint('Gagal membaca data lokal lama: $error');
    }
  }

  Future<void> _migrateLegacyDataIfNeeded(String uid) async {
    if (_migrating) return;
    if (_pendingLegacyFavorites.isEmpty && _pendingLegacyHistory.isEmpty) {
      return;
    }
    _migrating = true;
    final favsToMigrate = Set<String>.of(_pendingLegacyFavorites);
    final historyToMigrate = List<HistoryEntry>.of(_pendingLegacyHistory);
    final backend = _backend;

    try {
      if (backend != null) {
        for (final wordId in favsToMigrate) {
          await backend.setFavorite(uid, wordId, true);
        }
        for (final entry in historyToMigrate) {
          await backend.addHistory(
            uid,
            word: entry.word,
            confidence: entry.confidence,
            time: entry.time,
          );
        }
      } else {
        _favoriteIds.addAll(favsToMigrate);
        for (final entry in historyToMigrate) {
          if (!_history.any((h) => h.id == entry.id)) {
            _history.add(entry);
          }
        }
        _sortHistory();
        notifyListeners();
      }

      _pendingLegacyFavorites.clear();
      _pendingLegacyHistory.clear();
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_legacyGuestFavoritesKey);
      await prefs.remove(_legacyGuestHistoryKey);
      showAppMessage(
        'Data favorit & riwayat lokal lama berhasil dipindahkan ke akunmu.',
      );
    } catch (error) {
      debugPrint('Gagal memigrasikan data lokal lama: $error');
    } finally {
      _migrating = false;
    }
  }

  void _watchWords() {
    _wordsSub?.cancel();
    _wordsSub = _backend!.watchWords().listen(
      (items) {
        final seedById = {for (final w in kSeedWords) w.id: w};
        final merged = <Word>[];
        final seenIds = <String>{};

        for (final w in items) {
          final isLegacySeed =
              w.id.startsWith('letter_') || w.id.startsWith('word_');
          final seed = seedById[w.id];
          if (isLegacySeed && seed == null && !w.hasImage) {
            // Sembunyikan kosakata bawaan lama yang belum memiliki gambar.
            continue;
          }
          seenIds.add(w.id);
          if (seed != null && !w.hasImage) {
            merged.add(
              w.copyWith(
                imageUrl: seed.imageUrl,
                category: seed.category,
                howTo: w.howTo.isEmpty ? seed.howTo : w.howTo,
              ),
            );
          } else {
            merged.add(w);
          }
        }

        for (final seed in kSeedWords) {
          if (!seenIds.contains(seed.id)) {
            merged.add(seed);
          }
        }

        _words
          ..clear()
          ..addAll(merged)
          ..sort(_compareWords);
        _loadingWords = false;
        notifyListeners();
      },
      onError: (Object error) {
        _loadingWords = false;
        notifyListeners();
        showAppMessage(_messageFor(error));
      },
    );
  }

  Future<void> _syncRemoteCatalogIfAdmin(AuthUser user) async {
    if (_syncedCatalogRemote || !user.isAdmin || _backend == null) return;
    _syncedCatalogRemote = true;
    try {
      await _backend!.seedWords(kSeedWords, pruneUnimagedLegacy: true);
    } catch (error) {
      _syncedCatalogRemote = false;
      debugPrint('Sinkronisasi kamus bergambar tertunda: $error');
    }
  }

  void _handleAuthChanged() => _syncUser(authRepository.currentUser);

  void _syncUser(AuthUser user, {bool force = false}) {
    final uid = user.isGuest ? '' : user.id;
    if (!force && uid == _activeUid) return;
    _activeUid = uid;

    _favoritesSub?.cancel();
    _favoritesSub = null;
    _historySub?.cancel();
    _historySub = null;
    _favoriteIds.clear();
    _history.clear();

    if (uid.isEmpty) {
      notifyListeners();
      return;
    }

    if (_backend == null) {
      unawaited(_migrateLegacyDataIfNeeded(uid));
      notifyListeners();
      return;
    }

    _favoritesSub = _backend!.watchFavorites(uid).listen(
      (ids) {
        _favoriteIds
          ..clear()
          ..addAll(ids);
        notifyListeners();
      },
      onError: (Object error) => showAppMessage(_messageFor(error)),
    );

    _historySub = _backend!.watchHistory(uid).listen(
      (entries) {
        _history
          ..clear()
          ..addAll(entries);
        notifyListeners();
      },
      onError: (Object error) => showAppMessage(_messageFor(error)),
    );

    unawaited(_migrateLegacyDataIfNeeded(uid));
    unawaited(_syncRemoteCatalogIfAdmin(user));
    notifyListeners();
  }

  Future<void> _requireAdmin() async {
    if (!authRepository.currentUser.isAdmin) {
      throw const AppDataException(
        'Hanya admin yang boleh mengubah data kamus.',
      );
    }
  }

  String _messageFor(Object error) {
    if (error is AppDataException) return error.message;
    return 'Gagal memuat data dari server. Periksa koneksi internet.';
  }

  void _sortHistory() {
    _history.sort((a, b) => b.time.compareTo(a.time));
  }

  static int _compareWords(Word a, Word b) {
    final ca = categories.indexOf(a.category);
    final cb = categories.indexOf(b.category);
    final byCategory = (ca == -1 ? 99 : ca).compareTo(cb == -1 ? 99 : cb);
    if (byCategory != 0) return byCategory;
    return a.word.toLowerCase().compareTo(b.word.toLowerCase());
  }

  @override
  void dispose() {
    _wordsSub?.cancel();
    _favoritesSub?.cancel();
    _historySub?.cancel();
    if (_listeningAuth) {
      authRepository.removeListener(_handleAuthChanged);
      _listeningAuth = false;
    }
    super.dispose();
  }
}

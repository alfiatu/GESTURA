import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:flutter/foundation.dart';

import 'auth_repository.dart';
import 'auth_user.dart';
import 'user_directory.dart';

/// Autentikasi Firebase + profil pengguna di Firestore.
///
/// Peran disimpan di `users/{uid}.role`, bukan di klaim token, supaya admin
/// bisa dipromosikan tanpa Cloud Functions. Akun yang dinonaktifkan tetap ada
/// di Firebase Auth (client SDK tidak boleh menghapus akun lain), tetapi
/// dokumennya diberi `status: disabled` dan ditolak saat login atau memakai
/// data pengguna.
class FirebaseAuthRepository extends AuthRepository
    implements UserDirectory {
  FirebaseAuthRepository({
    fb.FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  }) : _auth = auth ?? fb.FirebaseAuth.instance,
       _firestore = firestore ?? FirebaseFirestore.instance;

  final fb.FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  StreamSubscription<fb.User?>? _authSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _usersSub;

  AuthUser _current = AuthUser.guest;
  List<AuthUser> _users = const [];
  bool _registering = false;

  @override
  AuthUser get currentUser => _current;

  @override
  List<AuthUser> get users => List.unmodifiable(_users);

  @override
  bool get supportsPermanentDeletion => false;

  /// Memulihkan sesi yang tersimpan lalu mulai mendengarkan perubahan login.
  Future<void> initialize() async {
    fb.User? initial;
    try {
      initial = await _auth.authStateChanges().first.timeout(
        const Duration(seconds: 8),
      );
    } catch (error) {
      debugPrint('Gagal membaca sesi Firebase: $error');
      initial = _auth.currentUser;
    }

    await _applyUser(initial);
    _authSub = _auth.authStateChanges().listen(_applyUser);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      await _applyUser(credential.user);
      if (_current.isGuest) {
        throw const AuthException(
          'Akun ini dinonaktifkan. Hubungi admin untuk mengaktifkan kembali.',
        );
      }
      return _current;
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_messageFor(error));
    }
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    if (cleanName.length < 3) {
      throw const AuthException('Nama minimal 3 karakter.');
    }
    if (!email.contains('@')) {
      throw const AuthException('Format email tidak valid.');
    }
    if (password.length < 6) {
      throw const AuthException('Kata sandi minimal 6 karakter.');
    }

    _registering = true;
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException('Akun gagal dibuat. Coba lagi.');
      }
      await user.updateDisplayName(cleanName);
      final normalizedEmail = user.email ?? email.trim().toLowerCase();
      await _firestore.collection('users').doc(user.uid).set({
        'name': cleanName,
        'email': normalizedEmail,
        'role': UserRole.member.id,
        'status': 'active',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      _current = AuthUser(
        id: user.uid,
        name: cleanName,
        email: normalizedEmail,
        role: UserRole.member,
      );
      notifyListeners();
      return _current;
    } on AuthException {
      rethrow;
    } catch (error) {
      throw AuthException(_messageFor(error));
    } finally {
      _registering = false;
    }
  }

  @override
  Future<AuthUser> updateProfileName(String name) async {
    final fbUser = _auth.currentUser;
    if (_current.isGuest || fbUser == null) {
      throw const AuthException('Masuk terlebih dulu untuk mengubah profil.');
    }
    final clean = name.trim();
    if (clean.length < 3) {
      throw const AuthException('Nama minimal 3 karakter.');
    }

    try {
      await fbUser.updateDisplayName(clean);
      await _firestore.collection('users').doc(fbUser.uid).update({
        'name': clean,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthException(_messageFor(error));
    }

    _current = _current.copyWith(name: clean);
    _users = [
      for (final user in _users)
        if (user.id == fbUser.uid) user.copyWith(name: clean) else user,
    ];
    _sortUsers();
    notifyListeners();
    return _current;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final clean = email.trim();
    if (!clean.contains('@')) {
      throw const AuthException('Format email tidak valid.');
    }
    try {
      await _auth.sendPasswordResetEmail(email: clean);
    } catch (error) {
      throw AuthException(_messageFor(error));
    }
  }

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    _cancelUsers();
    _current = AuthUser.guest;
    _users = const [];
    notifyListeners();
  }

  // ---- UserDirectory ----

  @override
  Future<void> updateRole(String userId, UserRole role) async {
    final matches = _users.where((user) => user.id == userId);
    final target = matches.isEmpty ? null : matches.first;
    if (target == null) {
      throw const AuthException('Pengguna tidak ditemukan.');
    }
    if (target.role == role) return;
    if (target.isAdmin && role != UserRole.admin && _adminCount <= 1) {
      throw const AuthException(
        'Tidak bisa menurunkan admin terakhir. Jadikan pengguna lain admin dulu.',
      );
    }

    try {
      await _firestore.collection('users').doc(userId).update({
        'role': role.id,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthException(_messageFor(error));
    }

    _users = [
      for (final user in _users)
        if (user.id == userId) user.copyWith(role: role) else user,
    ];
    _sortUsers();
    if (_current.id == userId) {
      _current = _current.copyWith(role: role);
      if (!_current.isAdmin) {
        _cancelUsers();
      }
    }
    notifyListeners();
  }

  /// Menonaktifkan akun. Firebase Auth tidak mengizinkan client menghapus akun
  /// pengguna lain, jadi ini adalah bentuk hapus yang aman.
  @override
  Future<void> removeUser(String userId) async {
    if (_current.id == userId) {
      throw const AuthException(
        'Tidak bisa menghapus akun yang sedang dipakai. Keluar dulu.',
      );
    }
    final matches = _users.where((user) => user.id == userId);
    final target = matches.isEmpty ? null : matches.first;
    if (target == null) {
      throw const AuthException('Pengguna tidak ditemukan.');
    }
    if (target.isAdmin && _adminCount <= 1) {
      throw const AuthException('Tidak bisa menghapus admin terakhir.');
    }

    try {
      await _firestore.collection('users').doc(userId).update({
        'status': 'disabled',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (error) {
      throw AuthException(_messageFor(error));
    }

    _users = _users.where((user) => user.id != userId).toList();
    notifyListeners();
  }

  // ---- Internals ----

  int get _adminCount => _users.where((user) => user.isAdmin).length;

  Future<void> _applyUser(fb.User? user) async {
    // Saat proses register() sedang menulis profil baru, abaikan event
    // authStateChanges sementara agar nama tidak tertimpa potongan email.
    if (_registering && user != null) return;
    if (user == null) {
      _cancelUsers();
      _current = AuthUser.guest;
      _users = const [];
      notifyListeners();
      return;
    }

    try {
      final reference = _firestore.collection('users').doc(user.uid);
      var snapshot = await reference.get();
      if (!snapshot.exists) {
        await reference.set({
          'name': user.displayName?.trim().isNotEmpty == true
              ? user.displayName!.trim()
              : (user.email?.split('@').first ?? 'Pengguna'),
          'email': user.email ?? '',
          'role': UserRole.member.id,
          'status': 'active',
          'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        });
        snapshot = await reference.get();
      }

      final data = snapshot.data() ?? const <String, dynamic>{};
      if (data['status'] == 'disabled') {
        await _auth.signOut();
        _cancelUsers();
        _current = AuthUser.guest;
        _users = const [];
        notifyListeners();
        return;
      }

      _current = _userFrom(user.uid, data, fallbackEmail: user.email);
      if (_current.isAdmin) {
        _subscribeUsers();
      } else {
        _cancelUsers();
      }
    } catch (error) {
      // Offline atau rules menolak: jangan tampilkan admin palsu. Pengguna
      // tetap masuk sebagai member agar aplikasi tidak terkunci.
      debugPrint('Gagal memuat profil pengguna: $error');
      _cancelUsers();
      _current = AuthUser(
        id: user.uid,
        name: user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? 'Pengguna'),
        email: user.email ?? '',
        role: UserRole.member,
      );
    }
    notifyListeners();
  }

  void _subscribeUsers() {
    _usersSub ??= _firestore
        .collection('users')
        .where('status', isEqualTo: 'active')
        .snapshots()
        .listen(
          (snapshot) {
            _users = [
              for (final doc in snapshot.docs)
                _userFrom(doc.id, doc.data(), fallbackEmail: null),
            ];
            _sortUsers();
            notifyListeners();
          },
          onError: (Object error) {
            debugPrint('Gagal memuat daftar pengguna: $error');
          },
        );
  }

  void _cancelUsers() {
    _usersSub?.cancel();
    _usersSub = null;
    _users = const [];
  }

  void _sortUsers() {
    _users.sort((a, b) {
      final byRole = b.role.index.compareTo(a.role.index);
      if (byRole != 0) return byRole;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
  }

  AuthUser _userFrom(
    String id,
    Map<String, dynamic> data, {
    required String? fallbackEmail,
  }) {
    final role = switch (data['role']) {
      'admin' => UserRole.admin,
      _ => UserRole.member,
    };
    final name = (data['name'] as String?)?.trim();
    return AuthUser(
      id: id,
      name: name == null || name.isEmpty
          ? (fallbackEmail?.split('@').first ?? 'Pengguna')
          : name,
      email: (data['email'] as String?) ?? fallbackEmail ?? '',
      role: role,
    );
  }

  String _messageFor(Object error) {
    if (error is fb.FirebaseAuthException) {
      return switch (error.code) {
        'invalid-email' => 'Format email tidak valid.',
        'user-disabled' => 'Akun ini dinonaktifkan.',
        'user-not-found' ||
        'wrong-password' ||
        'invalid-credential' => 'Email atau kata sandi salah.',
        'email-already-in-use' => 'Email sudah terdaftar.',
        'weak-password' => 'Kata sandi terlalu lemah (minimal 6 karakter).',
        'network-request-failed' => 'Tidak ada koneksi internet.',
        'operation-not-allowed' =>
          'Login email belum diaktifkan di Firebase Console.',
        'too-many-requests' => 'Terlalu banyak percobaan. Coba lagi nanti.',
        _ => 'Gagal memproses akun: ${error.message ?? error.code}',
      };
    }
    return 'Gagal menghubungi server. Periksa koneksi internet.';
  }

  @override
  void dispose() {
    _authSub?.cancel();
    _cancelUsers();
    super.dispose();
  }
}

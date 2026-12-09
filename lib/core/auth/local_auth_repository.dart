import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../app_config.dart';
import 'auth_repository.dart';
import 'auth_user.dart';
import 'user_directory.dart';

/// Implementasi autentikasi sementara untuk pengembangan (Langkah 1–3).
///
/// Data akun hanya hidup di memori: hilang saat aplikasi ditutup. Ini
/// disengaja agar tidak ada basis pengguna palsu yang terbawa ke produksi.
/// Pada Langkah 4 kelas ini diganti `FirebaseAuthRepository` tanpa mengubah
/// layar.
///
/// Kata sandi tetap tidak disimpan mentah: yang disimpan hanya hash
/// SHA-256 dengan salt acak dan iterasi.
///
/// Saat [AppConfig.demoMode] aktif, satu akun admin contoh dibuat agar panel
/// admin bisa dicoba. Akun itu hanya ada di memori dan harus dihapus ketika
/// Firebase terpasang.
class LocalAuthRepository extends AuthRepository implements UserDirectory {
  LocalAuthRepository._() {
    if (AppConfig.demoMode) {
      final account = _LocalAccount.create(
        id: 'local-admin',
        name: AppConfig.demoAdminName,
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
        iterations: _iterations,
        role: UserRole.admin,
      );
      _accounts[account.user.email] = account;
    }
  }

  /// Instance bersih untuk pengujian, tanpa menyentuh singleton aplikasi.
  @visibleForTesting
  factory LocalAuthRepository.forTesting() = LocalAuthRepository._;

  static final LocalAuthRepository instance = LocalAuthRepository._();

  static const _iterations = 10000;

  final Map<String, _LocalAccount> _accounts = {};

  int _nextAccountId = 1;

  AuthUser _current = AuthUser.guest;

  @override
  AuthUser get currentUser => _current;

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final account = _accounts[key];
    if (account == null || !account.matches(password)) {
      throw const AuthException('Email atau kata sandi salah.');
    }
    _current = account.user;
    notifyListeners();
    return _current;
  }

  @override
  Future<AuthUser> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    if (name.trim().length < 3) {
      throw const AuthException('Nama minimal 3 karakter.');
    }
    if (!key.contains('@')) {
      throw const AuthException('Format email tidak valid.');
    }
    if (password.length < 6) {
      throw const AuthException('Kata sandi minimal 6 karakter.');
    }
    if (_accounts.containsKey(key)) {
      throw const AuthException('Email sudah terdaftar.');
    }

    final account = _LocalAccount.create(
      id: 'local-${_nextAccountId++}',
      name: name.trim(),
      email: key,
      password: password,
      iterations: _iterations,
      role: UserRole.member,
    );
    _accounts[key] = account;
    _current = account.user;
    notifyListeners();
    return _current;
  }

  @override
  Future<AuthUser> updateProfileName(String name) async {
    if (_current.isGuest) {
      throw const AuthException('Masuk terlebih dulu untuk mengubah profil.');
    }
    final clean = name.trim();
    if (clean.length < 3) {
      throw const AuthException('Nama minimal 3 karakter.');
    }
    final key = _keyFor(_current.id);
    if (key == null) {
      throw const AuthException('Akun tidak ditemukan.');
    }
    final updated = _accounts[key]!.withUser(_current.copyWith(name: clean));
    _accounts[key] = updated;
    _current = updated.user;
    notifyListeners();
    return _current;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    final clean = email.trim().toLowerCase();
    if (!clean.contains('@')) {
      throw const AuthException('Format email tidak valid.');
    }
    if (!_accounts.containsKey(clean)) {
      throw const AuthException('Email belum terdaftar pada pratinjau lokal.');
    }
  }

  @override
  Future<void> signOut() async {
    _current = AuthUser.guest;
    notifyListeners();
  }

  // ---- UserDirectory ----

  @override
  bool get supportsPermanentDeletion => true;

  @override
  List<AuthUser> get users {
    final list = _accounts.values.map((account) => account.user).toList();
    list.sort((a, b) {
      // Admin lebih dulu, lalu nama.
      final byRole = b.role.index.compareTo(a.role.index);
      if (byRole != 0) return byRole;
      return a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return List.unmodifiable(list);
  }

  @override
  Future<void> updateRole(String userId, UserRole role) async {
    final key = _keyFor(userId);
    if (key == null) {
      throw const AuthException('Pengguna tidak ditemukan.');
    }
    final account = _accounts[key]!;
    if (account.user.role == role) return;
    if (account.user.role == UserRole.admin && _adminCount <= 1) {
      throw const AuthException(
        'Tidak bisa menurunkan admin terakhir. Jadikan pengguna lain admin dulu.',
      );
    }
    final updated = account.withUser(account.user.copyWith(role: role));
    _accounts[key] = updated;
    if (_current.id == userId) _current = updated.user;
    notifyListeners();
  }

  @override
  Future<void> removeUser(String userId) async {
    if (_current.id == userId) {
      throw const AuthException(
        'Tidak bisa menghapus akun yang sedang dipakai. Keluar dulu.',
      );
    }
    final key = _keyFor(userId);
    if (key == null) {
      throw const AuthException('Pengguna tidak ditemukan.');
    }
    final account = _accounts[key]!;
    if (account.user.role == UserRole.admin && _adminCount <= 1) {
      throw const AuthException('Tidak bisa menghapus admin terakhir.');
    }
    _accounts.remove(key);
    notifyListeners();
  }

  int get _adminCount =>
      _accounts.values.where((a) => a.user.role == UserRole.admin).length;

  String? _keyFor(String userId) {
    for (final entry in _accounts.entries) {
      if (entry.value.user.id == userId) return entry.key;
    }
    return null;
  }
}

/// Akun lokal dengan kata sandi ter-hash.
class _LocalAccount {
  const _LocalAccount({
    required this.user,
    required this.salt,
    required this.passwordHash,
    required this.iterations,
  });

  factory _LocalAccount.create({
    required String id,
    required String name,
    required String email,
    required String password,
    required int iterations,
    required UserRole role,
  }) {
    final random = Random.secure();
    final salt = base64Encode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    return _LocalAccount(
      user: AuthUser(id: id, name: name, email: email, role: role),
      salt: salt,
      passwordHash: _hash(password, salt, iterations),
      iterations: iterations,
    );
  }

  final AuthUser user;
  final String salt;
  final String passwordHash;
  final int iterations;

  _LocalAccount withUser(AuthUser user) => _LocalAccount(
    user: user,
    salt: salt,
    passwordHash: passwordHash,
    iterations: iterations,
  );

  bool matches(String password) =>
      _hash(password, salt, iterations) == passwordHash;

  static String _hash(String password, String salt, int iterations) {
    List<int> bytes = utf8.encode('$salt:$password');
    for (var i = 0; i < iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return base64Encode(bytes);
  }
}

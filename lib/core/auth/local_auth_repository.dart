import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

import 'auth_repository.dart';
import 'auth_user.dart';

/// Implementasi autentikasi sementara untuk pengembangan (Langkah 1–3).
///
/// Data akun hanya hidup di memori: hilang saat aplikasi ditutup. Ini
/// disengaja agar tidak ada kredensial atau basis pengguna palsu yang
/// terbawa ke produksi. Pada Langkah 4 kelas ini diganti
/// `FirebaseAuthRepository` tanpa mengubah layar.
///
/// Kata sandi tetap tidak disimpan mentah: yang disimpan hanya hash
/// SHA-256 dengan salt acak dan iterasi.
class LocalAuthRepository extends AuthRepository {
  LocalAuthRepository._();

  static final LocalAuthRepository instance = LocalAuthRepository._();

  static const _iterations = 10000;

  final Map<String, _LocalAccount> _accounts = {};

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
      id: 'local-${_accounts.length + 1}',
      name: name.trim(),
      email: key,
      password: password,
      iterations: _iterations,
    );
    _accounts[key] = account;
    _current = account.user;
    notifyListeners();
    return _current;
  }

  @override
  Future<void> signOut() async {
    _current = AuthUser.guest;
    notifyListeners();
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
  }) {
    final random = Random.secure();
    final salt = base64Encode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    return _LocalAccount(
      user: AuthUser(
        id: id,
        name: name,
        email: email,
        role: UserRole.member,
      ),
      salt: salt,
      passwordHash: _hash(password, salt, iterations),
      iterations: iterations,
    );
  }

  final AuthUser user;
  final String salt;
  final String passwordHash;
  final int iterations;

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

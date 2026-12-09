import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/core/app_config.dart';
import 'package:gestura/core/auth/auth_repository.dart';
import 'package:gestura/core/auth/auth_user.dart';
import 'package:gestura/core/auth/local_auth_repository.dart';

void main() {
  group('akun admin demo', () {
    test('dibuat saat demoMode aktif dan bisa masuk', () async {
      final repo = LocalAuthRepository.forTesting();
      if (!AppConfig.demoMode) {
        // Tanpa demoMode memang tidak ada akun bawaan.
        expect(() => repo.signIn(email: AppConfig.demoAdminEmail, password: AppConfig.demoAdminPassword),
            throwsA(isA<AuthException>()));
        return;
      }

      final user = await repo.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );
      expect(user.role, UserRole.admin);
      expect(repo.currentUser.isAdmin, isTrue);
    });

    test('menolak kata sandi admin yang salah', () async {
      final repo = LocalAuthRepository.forTesting();
      expect(
        () => repo.signIn(
          email: AppConfig.demoAdminEmail,
          password: 'salah',
        ),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('UserDirectory', () {
    test('member baru terdaftar sebagai member', () async {
      final repo = LocalAuthRepository.forTesting();
      final user = await repo.register(
        name: 'Pengguna Uji',
        email: 'uji@gestura.local',
        password: 'rahasia123',
      );
      expect(user.role, UserRole.member);
      expect(repo.users.any((u) => u.email == 'uji@gestura.local'), isTrue);
    });

    test('admin diurutkan paling atas', () async {
      final repo = LocalAuthRepository.forTesting();
      await repo.register(
        name: 'Anggi',
        email: 'anggi@gestura.local',
        password: 'rahasia123',
      );
      final first = repo.users.first;
      expect(first.role, UserRole.admin);
    });

    test('member bisa dinaikkan menjadi admin', () async {
      final repo = LocalAuthRepository.forTesting();
      final member = await repo.register(
        name: 'Calon Admin',
        email: 'calon@gestura.local',
        password: 'rahasia123',
      );

      await repo.updateRole(member.id, UserRole.admin);

      final updated = repo.users.firstWhere((u) => u.id == member.id);
      expect(updated.role, UserRole.admin);
    });

    test('admin terakhir tidak bisa diturunkan', () async {
      final repo = LocalAuthRepository.forTesting();
      if (!AppConfig.demoMode) return;
      final admin = await repo.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );

      expect(
        () => repo.updateRole(admin.id, UserRole.member),
        throwsA(isA<AuthException>()),
      );
    });

    test('akun yang sedang dipakai tidak bisa dihapus', () async {
      final repo = LocalAuthRepository.forTesting();
      if (!AppConfig.demoMode) return;
      final admin = await repo.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );

      expect(
        () => repo.removeUser(admin.id),
        throwsA(isA<AuthException>()),
      );
    });

    test('member bisa dihapus admin', () async {
      final repo = LocalAuthRepository.forTesting();
      if (!AppConfig.demoMode) return;
      await repo.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );
      final member = await repo.register(
        name: 'Sementara',
        email: 'sementara@gestura.local',
        password: 'rahasia123',
      );
      // register() memindahkan sesi ke akun baru, jadi masuk lagi sebagai admin.
      await repo.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );

      await repo.removeUser(member.id);

      expect(repo.users.any((u) => u.id == member.id), isFalse);
    });

    test('pengguna tak dikenal menghasilkan AuthException', () async {
      final repo = LocalAuthRepository.forTesting();
      expect(
        () => repo.updateRole('tidak-ada', UserRole.admin),
        throwsA(isA<AuthException>()),
      );
      expect(
        () => repo.removeUser('tidak-ada'),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('Profil & Reset Kata Sandi', () {
    test('member dapat mengubah nama profilnya', () async {
      final repo = LocalAuthRepository.forTesting();
      await repo.register(
        name: 'Nama Lama',
        email: 'profil@gestura.local',
        password: 'rahasia123',
      );
      final updated = await repo.updateProfileName('Nama Baru');
      expect(updated.name, 'Nama Baru');
      expect(repo.currentUser.name, 'Nama Baru');
    });

    test('tamu tidak dapat mengubah nama profil', () async {
      final repo = LocalAuthRepository.forTesting();
      expect(
        () => repo.updateProfileName('Coba Ubah'),
        throwsA(isA<AuthException>()),
      );
    });

    test('sendPasswordReset memvalidasi email dan akun', () async {
      final repo = LocalAuthRepository.forTesting();
      await repo.register(
        name: 'Pemilik Akun',
        email: 'reset@gestura.local',
        password: 'rahasia123',
      );
      await repo.sendPasswordReset('reset@gestura.local');
      expect(
        () => repo.sendPasswordReset('bukan-email'),
        throwsA(isA<AuthException>()),
      );
    });
  });
}

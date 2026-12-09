import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/core/app_config.dart';
import 'package:gestura/core/auth/auth_service.dart';
import 'package:gestura/core/community/community_info.dart';
import 'package:gestura/core/seed_words.dart';
import 'package:gestura/data_store.dart';
import 'package:gestura/main.dart';
import 'package:gestura/screens/fullscreen_display_screen.dart';
import 'package:gestura/screens/text_to_sign_screen.dart';
import 'package:gestura/screens/two_way_chat_screen.dart';
import 'package:gestura/screens/word_form_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await authRepository.signOut();
  });

  testWidgets('Beranda tampil bersih tanpa duplikasi tombol Kamera/Kamus', (
    tester,
  ) async {
    await tester.pumpWidget(const GesturaApp());

    expect(find.text('Sahabat Gestura'), findsOneWidget);
    expect(find.text('Obrolan 2 Arah'), findsOneWidget);
    expect(find.text('Teks ke Isyarat'), findsOneWidget);
    expect(find.text('Buka Kamera'), findsNothing);
    expect(find.text('Mulai Menerjemahkan'), findsNothing);

    await tester.scrollUntilVisible(
      find.textContaining('Info Komunitas'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('Info Komunitas'), findsOneWidget);
  });

  testWidgets('kembali dari tab lain menuju Beranda', (tester) async {
    await tester.pumpWidget(const GesturaApp());

    await tester.tap(find.byTooltip('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Terjemahan'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.text('Sahabat Gestura'), findsOneWidget);
  });

  testWidgets('Teks ke Isyarat mengurai kalimat dan ejaan jari', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: TextToSignScreen(initialQuery: 'Tolong Budi')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tolong'), findsWidgets);
    expect(find.textContaining('5 LANGKAH'), findsOneWidget);
    expect(find.text('Putar urutan'), findsOneWidget);
  });

  testWidgets('tamu ditolak menyimpan favorit, member bisa menyimpan', (
    tester,
  ) async {
    await AppData.instance.initialize();
    const id = 'word_terima_kasih';
    expect(
      () => AppData.instance.toggleFavorite(id),
      throwsA(isA<AppDataException>()),
    );

    await authRepository.register(
      name: 'Member Uji',
      email: 'member.uji@gestura.local',
      password: 'password123',
    );
    await AppData.instance.toggleFavorite(id);
    expect(AppData.instance.isFavorite(id), isTrue);

    await authRepository.signOut();
    expect(AppData.instance.isFavorite(id), isFalse);
  });

  testWidgets('Kamus menampilkan foto dan terjemahan, kelola hanya Admin', (
    tester,
  ) async {
    await AppData.instance.initialize();
    await tester.pumpWidget(const GesturaApp());

    await tester.tap(find.byTooltip('Kamus'));
    await tester.pumpAndSettle();

    expect(find.text('Kamus Bisindo'), findsOneWidget);
    expect(find.text('Foto & terjemahan isyarat'), findsOneWidget);
    // Semua kosakata bawaan wajib memiliki foto gambar isyarat.
    expect(kSeedWords.every((w) => w.hasImage), isTrue);
    // Tombol tambah (+) tidak tampil untuk tamu
    expect(find.byTooltip('Tambah kosakata & foto'), findsNothing);
  });

  testWidgets('perubahan kamus dan info komunitas hanya untuk Admin', (
    tester,
  ) async {
    await AppData.instance.initialize();

    // Non-admin ditolak di UI form kosakata
    await tester.pumpWidget(const MaterialApp(home: WordFormScreen()));
    expect(find.text('Akses ditolak'), findsOneWidget);

    // Member biasa ditolak menambah kosakata maupun info komunitas
    await authRepository.register(
      name: 'Bukan Admin',
      email: 'member.biasa@gestura.local',
      password: 'password123',
    );
    expect(
      () => AppData.instance.addWord(
        word: 'Uji',
        meaning: 'Coba',
        category: 'Sapaan',
      ),
      throwsA(isA<AppDataException>()),
    );
    expect(
      () => AppData.instance.addCommunityPost(
        title: 'Judul',
        category: CommunityCategory.berita,
        region: 'Malang',
        location: 'Malang',
        summary: 'Ringkasan',
        body: 'Isi',
      ),
      throwsA(isA<AppDataException>()),
    );

    // Admin dapat menambah kosakata bergambar & mengelola info komunitas
    if (AppConfig.demoMode) {
      await authRepository.signIn(
        email: AppConfig.demoAdminEmail,
        password: AppConfig.demoAdminPassword,
      );
      await AppData.instance.addWord(
        word: 'Uji Gambar',
        meaning: 'Contoh kosakata dengan gambar',
        category: 'Sapaan',
        imageUrl: 'assets/sign_uji.png',
      );
      final createdWord = AppData.instance.findWord('Uji Gambar');
      expect(createdWord, isNotNull);
      expect(createdWord!.hasImage, isTrue);
      expect(createdWord.imageUrl, 'assets/sign_uji.png');
      await AppData.instance.deleteWord(createdWord.id);

      // Verifikasi tambah kosakata via UI WordFormScreen tidak menimbulkan error.
      // Index 0 = URL gambar (opsional), Index 1 = Kata *, Index 2 = Arti *.
      await tester.pumpWidget(const MaterialApp(home: WordFormScreen()));
      await tester.enterText(find.byType(TextFormField).at(1), 'Kampus Uji');
      await tester.enterText(
        find.byType(TextFormField).at(2),
        'Tempat kuliah bersama',
      );
      await tester.scrollUntilVisible(
        find.text('Simpan'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      final uiAdded = AppData.instance.findWord('Kampus Uji');
      expect(uiAdded, isNotNull);
      await AppData.instance.deleteWord(uiAdded!.id);

      await AppData.instance.addCommunityPost(
        title: 'Info Uji Admin',
        category: CommunityCategory.kegiatan,
        region: 'Malang',
        location: 'Kota Malang',
        summary: 'Ringkasan uji',
        body: 'Isi lengkap uji',
      );
      final added = AppData.instance
          .communityPostsFor('Malang')
          .firstWhere((p) => p.title == 'Info Uji Admin');
      expect(AppData.instance.isCustomCommunityPost(added.id), isTrue);
      await AppData.instance.deleteCommunityPost(added.id);
      expect(AppData.instance.isCustomCommunityPost(added.id), isFalse);
    }
  });

  testWidgets('Obrolan 2 Arah menampilkan isyarat & balasan langkah BISINDO', (
    tester,
  ) async {
    await AppData.instance.initialize();
    await tester.pumpWidget(
      const MaterialApp(
        home: TwoWayChatScreen(initialSignedText: 'Terima Kasih'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Obrolan 2 Arah'), findsOneWidget);
    expect(find.text('Terima Kasih'), findsOneWidget);
    expect(find.text('Bacakan'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Kamu bahagia');
    await tester.pump();
    await tester.tap(find.byTooltip('Kirim balasan'));
    await tester.pumpAndSettle();

    expect(find.text('Kamu bahagia'), findsOneWidget);
    expect(find.text('Lihat 2 langkah isyarat ->'), findsOneWidget);
  });

  testWidgets('Layar Penuh menyediakan aksi suara dan balas 2 arah', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: FullscreenDisplayScreen(text: 'Permisi')),
    );
    await tester.pumpAndSettle();

    expect(find.text('Permisi'), findsOneWidget);
    expect(find.text('Bacakan'), findsOneWidget);
    expect(find.text('Balas 2 Arah'), findsOneWidget);
  });
}

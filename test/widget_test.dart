import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/main.dart';

void main() {
  testWidgets('shell utama Gestura tampil', (tester) async {
    await tester.pumpWidget(const GesturaApp());

    expect(find.text('Gestura'), findsOneWidget);
    expect(find.text('Mulai Menerjemahkan'), findsOneWidget);
    expect(find.text('Kamus'), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('kembali dari tab lain menuju Beranda', (tester) async {
    await tester.pumpWidget(const GesturaApp());

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Riwayat'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      3,
    );

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // PopScope menahan aplikasi agar tidak tertutup dari tab Riwayat.
    expect(
      tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,
      0,
    );
  });
}

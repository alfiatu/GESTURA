import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gestura/main.dart';

void main() {
  testWidgets('shell utama Gestura tampil', (tester) async {
    await tester.pumpWidget(const GesturaApp());

    expect(find.text('Gestura'), findsOneWidget);
    expect(find.text('Mulai Menerjemahkan'), findsOneWidget);
    expect(find.text('Kamus'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}

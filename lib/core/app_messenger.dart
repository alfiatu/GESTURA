import 'package:flutter/material.dart';

/// Kunci messenger global agar lapisan data bisa menampilkan pesan kesalahan
/// tanpa harus menerima BuildContext dari layar.
final GlobalKey<ScaffoldMessengerState> appMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

void showAppMessage(String message) {
  final messenger = appMessengerKey.currentState;
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

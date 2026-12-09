import 'package:flutter/material.dart';

import 'core/app_messenger.dart';
import 'core/auth/auth_service.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/preferences/app_preferences.dart';
import 'data_store.dart';
import 'screens/main_shell.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppPreferences.instance.initialize();
  await AppPreferences.instance.detectLocationFromDevice(silent: true);
  await FirebaseBootstrap.initialize();
  await initializeAuthRepository();
  await AppData.instance.initialize();
  runApp(const GesturaApp());
}

class GesturaApp extends StatelessWidget {
  const GesturaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppPreferences.instance,
      builder: (context, _) {
        final prefs = AppPreferences.instance;
        return MaterialApp(
          title: 'Gestura',
          debugShowCheckedModeBanner: false,
          scaffoldMessengerKey: appMessengerKey,
          theme: buildAppTheme(),
          darkTheme: buildDarkAppTheme(),
          themeMode: prefs.themeMode,
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: TextScaler.linear(prefs.textScale.factor),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const MainShell(),
        );
      },
    );
  }
}

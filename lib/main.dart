// lib/main.dart
// SahiTaul (सही तौल) - Offline scale and bill checker

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/phone_profile_provider.dart';
import 'providers/scan_provider.dart';
import 'app_router.dart';
import 'utils/app_theme.dart' show lightTheme, darkTheme;
import 'ui/screens/setup_screen.dart';
import 'ui/screens/home_screen.dart';

void main() {
  runApp(const SahiTaulApp());
}

class SahiTaulApp extends StatelessWidget {
  const SahiTaulApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => PhoneProfileProvider()),
        ChangeNotifierProvider(create: (_) => ScanProvider()),
      ],
      child: MaterialApp(
        title: 'SahiTaul (सही तौल)',
        debugShowCheckedModeBanner: false,
        theme: lightTheme,
        darkTheme: darkTheme,
        themeMode: ThemeMode.system,
        onGenerateRoute: AppRouter.generateRoute,
        initialRoute: SetupScreen.routeName,
      ),
    );
  }
}
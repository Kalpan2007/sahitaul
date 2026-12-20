import 'package:flutter/material.dart';

import 'app_state.dart';
import 'ui/screens/home_screen.dart';
import 'ui/screens/setup_screen.dart';
import 'ui/theme.dart';

class SahiTaulApp extends StatefulWidget {
  const SahiTaulApp({super.key, required this.services});
  final AppServices services;

  @override
  State<SahiTaulApp> createState() => _SahiTaulAppState();
}

class _SahiTaulAppState extends State<SahiTaulApp> {
  late final AppState _state = AppState(widget.services);

  @override
  void initState() {
    super.initState();
    _state.load();
  }

  @override
  void dispose() {
    widget.services.voice?.dispose();
    _state.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: _state,
      child: MaterialApp(
        title: 'SahiTaul',
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        home: const _Start(),
      ),
    );
  }
}

/// Shows Setup on first launch, otherwise Home.
class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    if (!state.loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return state.profile == null ? const SetupScreen() : const HomeScreen();
  }
}

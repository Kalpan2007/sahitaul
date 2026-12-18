// SahiTaul (सही तौल) — checks a shop's scale and bill, offline.

import 'package:flutter/material.dart';

import 'app.dart';
import 'app_state.dart';
import 'data/app_store.dart';
import 'vision/isolate_reader.dart';
import 'voice/speech_voice_input.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await SqliteStore.open();
  runApp(
    SahiTaulApp(
      services: AppServices(
        store: store,
        voice: SpeechVoiceInput(),
        digitReaderFactory: IsolateDigitReader.new,
      ),
    ),
  );
}

// SahiTaul (सही तौल) — checks a shop's scale and bill, offline.

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'app.dart';
import 'app_state.dart';
import 'data/app_store.dart';
import 'map/location_source.dart';
import 'map/map_sync.dart';
import 'map/supabase_trust_map_repository.dart';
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
        trustMap: await _trustMap(),
      ),
    ),
  );
}

/// The Trust Map only when SUPABASE_URL and SUPABASE_ANON_KEY were given
/// with --dart-define (docs/SUPABASE_SETUP.md). Only the anon key is ever
/// used in the app. Without them, or if setup fails, the map is hidden and
/// everything else works.
Future<TrustMapServices?> _trustMap() async {
  if (!trustMapConfigured) return null;
  try {
    await Supabase.initialize(
      url: supabaseUrl,
      publishableKey: supabaseAnonKey,
    );
  } catch (e) {
    debugPrint('Trust Map disabled: $e');
    return null;
  }
  return TrustMapServices(
    repo: SupabaseTrustMapRepository(Supabase.instance.client),
    location: GeolocatorLocationSource(),
  );
}

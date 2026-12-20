// App-wide state with plain ChangeNotifier (PRD §3.4: no state library).

import 'package:flutter/widgets.dart';

import 'data/app_store.dart';
import 'data/models.dart';
import 'map/map_sync.dart';
import 'platform/share_and_pay.dart';
import 'vision/digit_reader.dart';
import 'voice/voice_input.dart';

/// Everything the screens need from outside Flutter. Tests pass fakes.
class AppServices {
  AppServices({
    required this.store,
    this.voice,
    this.digitReaderFactory,
    this.trustMap,
    this.shareAndPay = const PlatformShareAndPay(),
    DateTime Function()? clock,
  }) : now = clock ?? DateTime.now;

  final AppStore store;

  /// Null when the phone has no speech recogniser at all.
  final VoiceInput? voice;

  /// Creates the camera digit reader. Null hides the camera everywhere.
  final DigitReaderFactory? digitReaderFactory;

  /// Null when Supabase is not configured: the map is hidden and the rest
  /// of the app works as before (PRD §9).
  final TrustMapServices? trustMap;

  final ShareAndPay shareAndPay;

  final DateTime Function() now;
}

class AppState extends ChangeNotifier {
  AppState(this.services)
    : mapSync = services.trustMap == null
          ? null
          : MapSync(services: services.trustMap!, store: services.store);

  final AppServices services;

  /// Null when the Trust Map is not configured.
  final MapSync? mapSync;
  AppStore get store => services.store;

  bool loaded = false;
  PhoneProfile? profile;
  AppLanguage language = AppLanguage.both;
  DisplayUnit displayUnit = DisplayUnit.grams;

  /// Increases whenever a bill or scale check is saved, so lists reload.
  int historyVersion = 0;

  Future<void> load() async {
    profile = await store.loadProfile();
    language = AppLanguage.fromCode(await store.getSetting('language'));
    displayUnit = DisplayUnit.fromCode(await store.getSetting('display_unit'));
    loaded = true;
    notifyListeners();
    mapSync?.start();
  }

  @override
  void dispose() {
    mapSync?.dispose();
    super.dispose();
  }

  Future<void> savePhone({
    required int weightGrams,
    String? note,
    required AppLanguage language,
  }) async {
    await store.saveProfile(weightGrams, note);
    await store.setSetting('language', language.code);
    this.language = language;
    profile = await store.loadProfile();
    notifyListeners();
  }

  Future<void> setDisplayUnit(DisplayUnit unit) async {
    if (unit == displayUnit) return;
    displayUnit = unit;
    notifyListeners();
    await store.setSetting('display_unit', unit.code);
  }

  Future<void> addBill(BillRecord bill) async {
    await store.insertBill(bill);
    historyVersion++;
    notifyListeners();
  }

  Future<void> addScaleCheck(ScaleCheckRecord check) async {
    await store.insertScaleCheck(check);
    historyVersion++;
    notifyListeners();
  }

  /// Speech locale for the chosen language (PRD §7).
  String get speechLocale => language == AppLanguage.hindi ? 'hi_IN' : 'en_IN';
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
    : super(notifier: state);

  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Read without listening (for callbacks).
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

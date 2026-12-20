// Sends map checks, or keeps them in pending_map_checks until the phone is
// online again (PRD §9.11): retried when the app opens and every 5 minutes
// while it is open, up to 5 tries.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_map/flutter_map.dart' show TileProvider;

import '../data/app_store.dart';
import 'location_source.dart';
import 'map_models.dart';
import 'trust_map_repository.dart';

/// What the app needs for the Trust Map. Null in AppServices when Supabase
/// is not configured: the rest of the app works without it.
class TrustMapServices {
  TrustMapServices({
    required this.repo,
    required this.location,
    this.tileProviderFactory,
    this.retryEvery = const Duration(minutes: 5),
  });

  final TrustMapRepository repo;
  final LocationSource location;

  /// Tests pass a provider that never touches the network. Null: OSM tiles
  /// with the SahiTaul User-Agent and the built-in cache (PRD §9.10).
  final TileProvider Function()? tileProviderFactory;
  final Duration retryEvery;
}

enum SendOutcome { sent, queued }

class SendResult {
  const SendResult.sent(SubmitResult this.result) : outcome = SendOutcome.sent;
  const SendResult.queued() : outcome = SendOutcome.queued, result = null;
  final SendOutcome outcome;
  final SubmitResult? result;
}

class MapSync extends ChangeNotifier {
  MapSync({required this.services, required this.store});

  final TrustMapServices services;
  final AppStore store;

  static const maxTries = 5;
  static const _shopsCacheKey = 'map_shops_cache';
  static const consentKey = 'map_consent';

  Timer? _timer;
  bool _flushing = false;

  TrustMapRepository get repo => services.repo;

  /// Retry now and then every [TrustMapServices.retryEvery].
  void start() {
    unawaited(flushPending());
    _timer = Timer.periodic(services.retryEvery, (_) => flushPending());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<SendResult> submitOrQueue(MapCheckDraft draft) async {
    try {
      final r = await repo.submitCheck(draft);
      notifyListeners();
      return SendResult.sent(r);
    } on MapOffline {
      await store.addPendingMapCheck(draft);
      notifyListeners();
      return const SendResult.queued();
    }
  }

  /// Tries each waiting check once. Returns how many reached the server.
  /// A check the server answered is removed even if it was refused: the
  /// server applied its rules and resending would not change that.
  Future<int> flushPending() async {
    if (_flushing) return 0;
    _flushing = true;
    var sent = 0;
    try {
      for (final p in await store.listPendingMapChecks()) {
        if (p.tries >= maxTries) continue;
        try {
          await repo.submitCheck(p.draft);
          await store.deletePendingMapCheck(p.id);
          sent++;
        } on MapOffline {
          await store.setPendingMapCheckTries(p.id, p.tries + 1);
          // Still offline: leave the rest for the next round.
          await _countTryForRest(after: p.id);
          break;
        } on MapServerError {
          await store.setPendingMapCheckTries(p.id, p.tries + 1);
        }
      }
    } finally {
      _flushing = false;
    }
    if (sent > 0) notifyListeners();
    return sent;
  }

  Future<void> _countTryForRest({required int after}) async {
    for (final p in await store.listPendingMapChecks()) {
      if (p.id > after && p.tries < maxTries) {
        await store.setPendingMapCheckTries(p.id, p.tries + 1);
      }
    }
  }

  /// Puts checks that used all their tries back in the queue.
  Future<void> retryStopped() async {
    for (final p in await store.listPendingMapChecks()) {
      if (p.tries >= maxTries) await store.setPendingMapCheckTries(p.id, 0);
    }
    await flushPending();
    notifyListeners();
  }

  /// Loads shops from the server and keeps a copy, so a check can still be
  /// added (and queued) at a known shop without internet.
  Future<List<ShopOnMap>> loadShops() async {
    final shops = await repo.loadShops();
    await store.setSetting(
      _shopsCacheKey,
      jsonEncode([for (final s in shops) s.toJson()]),
    );
    return shops;
  }

  Future<List<ShopOnMap>> cachedShops() async {
    final raw = await store.getSetting(_shopsCacheKey);
    if (raw == null) return const [];
    return [
      for (final j in jsonDecode(raw) as List)
        ShopOnMap.fromJson((j as Map).cast<String, Object?>()),
    ];
  }

  Future<bool> hasConsent() async =>
      (await store.getSetting(consentKey)) == '1';

  Future<void> giveConsent() => store.setSetting(consentKey, '1');
}

import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/scale_check.dart';
import '../../core/trust_map_rules.dart';
import '../../map/location_source.dart';
import '../../map/map_models.dart';
import '../../map/map_sync.dart';
import '../i18n.dart';
import 'map_widgets.dart';

/// Result of "Add to Trust Map": a message for the result screen, and
/// whether the check left the phone (sent or queued).
class AddToMapOutcome {
  const AddToMapOutcome(this.message, {this.done = false, this.ok = false});
  final String message;

  /// Sent or queued: the button should not be offered again.
  final bool done;

  /// Accepted, or waiting for internet.
  final bool ok;
}

/// PRD §9.7, §9.9, §9.11. Returns null when the user said "Not now" or
/// closed a dialog: nothing is sent.
Future<AddToMapOutcome?> addCheckToMap(
  BuildContext context,
  FinalVerdict verdict, {
  Shop? shop,
}) async {
  final state = AppScope.read(context);
  final sync = state.mapSync!;
  final services = state.services.trustMap!;

  if (!await sync.hasConsent()) {
    if (!context.mounted) return null;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        key: const Key('consent_dialog'),
        title: BiText(MapS.addToMap),
        content: BiText(MapS.consent),
        actions: [
          TextButton(
            key: const Key('consent_not_now'),
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(MapS.notNow.of(dialog)),
          ),
          FilledButton(
            key: const Key('consent_share'),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(MapS.share.of(dialog)),
          ),
        ],
      ),
    );
    if (ok != true) return null;
    await sync.giveConsent();
  }

  final GpsFix fix;
  try {
    fix = await services.location.current();
  } on LocationUnavailable catch (e) {
    return AddToMapOutcome(e.message);
  }
  if (fix.accuracyM > maxAccuracyM) {
    return AddToMapOutcome(MapCheckReason.gpsNotAccurate.message);
  }

  // The shop: the one picked on the map, or the nearest one.
  List<ShopOnMap> shops;
  try {
    shops = await sync.loadShops();
  } on MapOffline {
    shops = await sync.cachedShops();
  } on MapServerError {
    shops = await sync.cachedShops();
  }
  double dist(Shop s) => distanceM(fix.lat, fix.lng, s.lat, s.lng);

  Shop? target = shop;
  if (target == null) {
    final near = [
      for (final s in shops)
        if (dist(s.shop) <= maxDistanceM) s.shop,
    ]..sort((a, b) => dist(a).compareTo(dist(b)));
    if (near.isEmpty) {
      final any = shops.isNotEmpty;
      return AddToMapOutcome(
        any ? MapCheckReason.tooFarFromShop.message : MapS.noShopNear,
      );
    }
    if (!context.mounted) return null;
    target = await _pickShop(context, near, dist);
    if (target == null) return null;
  }

  // The app checks first (PRD §9.5); the server checks everything again.
  final e = checkEligibility(
    userLat: fix.lat,
    userLng: fix.lng,
    shopLat: target.lat,
    shopLng: target.lng,
    accuracyM: fix.accuracyM,
    submissionsToday: 0,
    alreadyCountedToday: false,
  );
  if (!e.eligible) return AddToMapOutcome(e.reason!.message);

  final input = verdict.shown.input;
  final draft = MapCheckDraft(
    shopId: target.id,
    shopName: target.name,
    phoneG: input.phoneWeight,
    aG: input.readingA,
    gG: input.readingG,
    tG: input.readingT,
    stepG: input.step.round(),
    confirmed: verdict.isConfirmedRed,
    fix: fix,
    checkedAt: state.services.now(),
  );

  final SendResult sent;
  try {
    sent = await sync.submitOrQueue(draft);
  } on MapServerError catch (err) {
    return AddToMapOutcome('${MapS.notSent} ${err.message}');
  }
  if (sent.outcome == SendOutcome.queued) {
    return AddToMapOutcome(MapS.willBeAdded.en, done: true, ok: true);
  }
  final r = sent.result!;
  if (!r.accepted) {
    return AddToMapOutcome(
      MapCheckReason.fromCode(r.reason)?.message ?? MapS.notSent,
    );
  }
  if (!r.counted) {
    return AddToMapOutcome(
      MapCheckReason.alreadyCountedToday.message,
      done: true,
      ok: true,
    );
  }
  return AddToMapOutcome(MapS.added.en, done: true, ok: true);
}

Future<Shop?> _pickShop(
  BuildContext context,
  List<Shop> near,
  double Function(Shop) dist,
) {
  return showDialog<Shop>(
    context: context,
    builder: (dialog) {
      var picked = near.first;
      return StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          key: const Key('pick_shop_dialog'),
          title: BiText(MapS.addToMap),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final s in near)
                ListTile(
                  key: Key('pick_${s.id}'),
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    s.id == picked.id
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                  ),
                  title: Text(s.name),
                  subtitle: Text('${dist(s).round()} m'),
                  onTap: () => setState(() => picked = s),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialog).pop(),
              child: Text(MapS.notNow.of(context)),
            ),
            FilledButton(
              key: const Key('add_check_confirm'),
              onPressed: () => Navigator.of(dialog).pop(picked),
              child: Text(MapS.addCheck.of(context)),
            ),
          ],
        ),
      );
    },
  );
}

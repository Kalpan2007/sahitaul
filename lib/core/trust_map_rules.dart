// Trust Map rules (PRD §9.2–9.5). Pure Dart: no Flutter imports.
// The server applies the same rules again (supabase/migrations); the app
// checks first so the user gets a clear message before anything is sent.

import 'dart:math' as math;

/// Only checks from the last 60 days count (PRD §9.3).
const labelWindowDays = 60;

/// PRD §9.5.
const maxAccuracyM = 50.0;
const maxDistanceM = 100.0;
const maxSubmissionsPerDay = 20;

/// PRD §9.8: duplicate shops.
const duplicateNameRadiusM = 30.0;
const duplicateAnyRadiusM = 10.0;
const maxPinDragM = 30.0;
const minShopName = 2;
const maxShopName = 60;

enum TrustLabel {
  passing('PASSING', 'Passed customer checks', 'ग्राहकों की जाँच में सही'),
  mixed('MIXED', 'Mixed results', 'मिले-जुले नतीजे'),
  differences(
    'DIFFERENCES',
    'Recent checks found differences',
    'हाल की जाँच में फ़र्क मिला',
  ),
  notEnough('NOT_ENOUGH', 'Not enough checks yet', 'अभी काफ़ी जाँच नहीं');

  const TrustLabel(this.code, this.text, this.hindi);
  final String code;

  /// Text on the map (PRD §9.2). Facts only, never accusations.
  final String text;
  final String hindi;

  static TrustLabel fromCode(String code) =>
      values.firstWhere((l) => l.code == code);
}

/// Per-shop counts from the server's `shop_stats` (PRD §9.3).
class ShopStats {
  const ShopStats({
    required this.distinctUsers,
    required this.green,
    required this.yellow,
    required this.red,
    required this.redUsers,
  });

  final int distinctUsers;
  final int green;

  /// YELLOW checks plus RED checks not confirmed by a second test.
  final int yellow;

  /// RED checks confirmed by a second test.
  final int red;
  final int redUsers;

  int get decided => green + red;
  int get total => green + yellow + red;
}

/// PRD §9.4, in this order, with whole-number maths only.
TrustLabel trustLabel(ShopStats s) {
  final decided = s.green + s.red;
  if (s.distinctUsers < 5) return TrustLabel.notEnough;
  if (s.redUsers >= 3 && decided > 0 && s.red * 10 >= decided * 3) {
    return TrustLabel.differences;
  }
  if (s.green >= 5 && s.green * 10 >= decided * 9 && s.redUsers <= 1) {
    return TrustLabel.passing;
  }
  return TrustLabel.mixed;
}

/// `"<green> of <total> checks passed"` (PRD §9.2).
String passedText(ShopStats s) => '${s.green} of ${s.total} checks passed';

enum MapCheckReason {
  gpsNotAccurate(
    'GPS_NOT_ACCURATE',
    'Location is not accurate. Move near a window or outside and try again.',
  ),
  tooFarFromShop(
    'TOO_FAR_FROM_SHOP',
    'You need to be at the shop to add a check.',
  ),
  dailyLimit(
    'DAILY_LIMIT',
    'You have added the most checks allowed today. Try again tomorrow.',
  ),
  alreadyCountedToday(
    'ALREADY_COUNTED_TODAY',
    'Saved. Only your first check at this shop today counts on the map.',
  );

  const MapCheckReason(this.code, this.message);
  final String code;
  final String message;

  static MapCheckReason? fromCode(String? code) {
    for (final r in values) {
      if (r.code == code) return r;
    }
    return null;
  }
}

class MapEligibility {
  const MapEligibility({
    required this.eligible,
    required this.counted,
    required this.reason,
    required this.distanceM,
  });

  /// The check may be sent (and is saved).
  final bool eligible;

  /// It counts towards the shop's label.
  final bool counted;
  final MapCheckReason? reason;
  final double distanceM;
}

/// PRD §9.5, checked in the order of the table.
MapEligibility checkEligibility({
  required double userLat,
  required double userLng,
  required double shopLat,
  required double shopLng,
  required double accuracyM,
  required int submissionsToday,
  required bool alreadyCountedToday,
}) {
  final dist = distanceM(userLat, userLng, shopLat, shopLng);
  MapEligibility refuse(MapCheckReason r) => MapEligibility(
    eligible: false,
    counted: false,
    reason: r,
    distanceM: dist,
  );
  if (accuracyM > maxAccuracyM) return refuse(MapCheckReason.gpsNotAccurate);
  if (dist > maxDistanceM) return refuse(MapCheckReason.tooFarFromShop);
  if (submissionsToday >= maxSubmissionsPerDay) {
    return refuse(MapCheckReason.dailyLimit);
  }
  if (alreadyCountedToday) {
    return MapEligibility(
      eligible: true,
      counted: false,
      reason: MapCheckReason.alreadyCountedToday,
      distanceM: dist,
    );
  }
  return MapEligibility(
    eligible: true,
    counted: true,
    reason: null,
    distanceM: dist,
  );
}

const _earthRadiusM = 6371000.0;

/// Great-circle (haversine) distance in metres.
double distanceM(double lat1, double lng1, double lat2, double lng2) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(lat2 - lat1);
  final dLng = rad(lng2 - lng1);
  final a =
      math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(lat1)) *
          math.cos(rad(lat2)) *
          math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusM * math.asin(math.min(1, math.sqrt(a)));
}

/// The calendar day in India (UTC+5:30), as `yyyy-mm-dd`.
String indiaDay(DateTime t) {
  final ist = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  String two(int v) => v.toString().padLeft(2, '0');
  return '${ist.year}-${two(ist.month)}-${two(ist.day)}';
}

/// Same letters after lowercasing and removing spaces and punctuation
/// (PRD §9.8). Keeps Devanagari letters.
String normalizeShopName(String name) =>
    name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9ऀ-ॿ]'), '');

/// Null if the name is fine, else a message.
String? validateShopName(String name) {
  final n = name.trim().length;
  if (n < minShopName || n > maxShopName) {
    return 'Shop name must be $minShopName to $maxShopName letters.';
  }
  return null;
}

// Trust Map data passed between the app, the queue and the server (PRD §9).
// Pure Dart: no Flutter or Supabase imports.

import '../core/trust_map_rules.dart';

class Shop {
  const Shop({
    required this.id,
    required this.name,
    this.area,
    required this.lat,
    required this.lng,
    this.isTest = false,
    this.upiId,
    this.isClaimed = false,
  });

  final String id;
  final String name;
  final String? area;
  final double lat;
  final double lng;

  /// Added during testing: always shows a "Test" tag (PRD §9.8).
  final bool isTest;
  final String? upiId;
  final bool isClaimed;

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'area': area,
    'lat': lat,
    'lng': lng,
    'is_test': isTest,
    if (upiId != null) 'upi_id': upiId,
    if (isClaimed) 'is_claimed': isClaimed,
  };

  factory Shop.fromJson(Map<String, Object?> j) => Shop(
    id: j['id'] as String,
    name: j['name'] as String,
    area: j['area'] as String?,
    lat: (j['lat'] as num).toDouble(),
    lng: (j['lng'] as num).toDouble(),
    isTest: (j['is_test'] as bool?) ?? false,
    upiId: j['upi_id'] as String?,
    isClaimed: (j['is_claimed'] as bool?) ?? (j['claimed_at'] != null),
  );
}

/// A shop with its 60-day totals. Never contains user ids.
class ShopOnMap {
  const ShopOnMap({
    required this.shop,
    required this.stats,
    this.latestCheckAt,
  });

  final Shop shop;
  final ShopStats stats;
  final DateTime? latestCheckAt;

  TrustLabel get label => trustLabel(stats);

  Map<String, Object?> toJson() => {
    ...shop.toJson(),
    'distinct_users': stats.distinctUsers,
    'green': stats.green,
    'yellow': stats.yellow,
    'red': stats.red,
    'red_users': stats.redUsers,
    'latest_check_at': latestCheckAt?.toUtc().toIso8601String(),
  };

  factory ShopOnMap.fromJson(Map<String, Object?> j) => ShopOnMap(
    shop: Shop.fromJson(j),
    stats: ShopStats(
      distinctUsers: (j['distinct_users'] as num?)?.toInt() ?? 0,
      green: (j['green'] as num?)?.toInt() ?? 0,
      yellow: (j['yellow'] as num?)?.toInt() ?? 0,
      red: (j['red'] as num?)?.toInt() ?? 0,
      redUsers: (j['red_users'] as num?)?.toInt() ?? 0,
    ),
    latestCheckAt: j['latest_check_at'] == null
        ? null
        : DateTime.parse(j['latest_check_at'] as String),
  );
}

/// One GPS position. Only used on the phone and to send to the server,
/// which keeps the distance and accuracy, never the position (PRD §9.6).
class GpsFix {
  const GpsFix({required this.lat, required this.lng, required this.accuracyM});
  final double lat;
  final double lng;
  final double accuracyM;
}

/// A scale check to send to the map: raw readings only. The server
/// recomputes the status (PRD §9.6), so none is sent.
class MapCheckDraft {
  const MapCheckDraft({
    required this.shopId,
    required this.shopName,
    required this.phoneG,
    required this.aG,
    required this.gG,
    required this.tG,
    required this.stepG,
    required this.confirmed,
    required this.fix,
    required this.checkedAt,
  });

  final String shopId;

  /// For showing in the pending list only; not sent.
  final String shopName;
  final double phoneG;
  final double aG;
  final double gG;
  final double tG;
  final int stepG;
  final bool confirmed;
  final GpsFix fix;
  final DateTime checkedAt;

  Map<String, Object?> toJson() => {
    'shop_id': shopId,
    'shop_name': shopName,
    'p_g': phoneG,
    'a_g': aG,
    'g_g': gG,
    't_g': tG,
    'step_g': stepG,
    'confirmed': confirmed,
    'lat': fix.lat,
    'lng': fix.lng,
    'accuracy_m': fix.accuracyM,
    'checked_at': checkedAt.toUtc().toIso8601String(),
  };

  factory MapCheckDraft.fromJson(Map<String, Object?> j) => MapCheckDraft(
    shopId: j['shop_id'] as String,
    shopName: (j['shop_name'] as String?) ?? '',
    phoneG: (j['p_g'] as num).toDouble(),
    aG: (j['a_g'] as num).toDouble(),
    gG: (j['g_g'] as num).toDouble(),
    tG: (j['t_g'] as num).toDouble(),
    stepG: (j['step_g'] as num).toInt(),
    confirmed: j['confirmed'] as bool,
    fix: GpsFix(
      lat: (j['lat'] as num).toDouble(),
      lng: (j['lng'] as num).toDouble(),
      accuracyM: (j['accuracy_m'] as num).toDouble(),
    ),
    checkedAt: DateTime.parse(j['checked_at'] as String),
  );
}

/// What `submit_map_check` answered.
class SubmitResult {
  const SubmitResult({
    required this.accepted,
    required this.counted,
    this.reason,
    this.status,
  });

  final bool accepted;
  final bool counted;

  /// A [MapCheckReason] code or a reading error code from the server.
  final String? reason;
  final String? status;

  factory SubmitResult.fromJson(Map<String, Object?> j) => SubmitResult(
    accepted: j['accepted'] as bool? ?? false,
    counted: j['counted'] as bool? ?? false,
    reason: j['reason'] as String?,
    status: j['status'] as String?,
  );
}

/// A shop close to a new pin, returned by `add_shop` (PRD §9.8).
class NearbyShop {
  const NearbyShop({
    required this.id,
    required this.name,
    this.area,
    required this.distanceM,
  });
  final String id;
  final String name;
  final String? area;
  final double distanceM;
}

/// What `add_shop` answered.
class AddShopResult {
  const AddShopResult({
    required this.created,
    this.shopId,
    this.reason,
    this.duplicates = const [],
  });

  final bool created;
  final String? shopId;
  final String? reason;
  final List<NearbyShop> duplicates;

  bool get isPossibleDuplicate => reason == 'POSSIBLE_DUPLICATE';

  factory AddShopResult.fromJson(Map<String, Object?> j) => AddShopResult(
    created: j['created'] as bool? ?? false,
    shopId: j['shop_id'] as String?,
    reason: j['reason'] as String?,
    duplicates: [
      for (final d in (j['duplicates'] as List?) ?? const [])
        NearbyShop(
          id: (d as Map)['id'] as String,
          name: d['name'] as String,
          area: d['area'] as String?,
          distanceM: (d['distance_m'] as num).toDouble(),
        ),
    ],
  );
}

/// One of the user's own map checks (History → My map checks).
class MyMapCheck {
  const MyMapCheck({
    required this.id,
    required this.shopName,
    required this.status,
    required this.counted,
    required this.checkedAt,
  });
  final String id;
  final String shopName;
  final String status;
  final bool counted;
  final DateTime checkedAt;
}

/// A check waiting in the local `pending_map_checks` table (PRD §9.11).
class PendingMapCheck {
  const PendingMapCheck({
    required this.id,
    required this.draft,
    required this.tries,
  });
  final int id;
  final MapCheckDraft draft;
  final int tries;
}

/// No internet, or the server could not be reached.
class MapOffline implements Exception {
  const MapOffline([this.cause]);
  final Object? cause;
  @override
  String toString() => 'MapOffline($cause)';
}

/// The server answered with an error (not a rule refusal).
class MapServerError implements Exception {
  const MapServerError(this.message);
  final String message;
  @override
  String toString() => 'MapServerError($message)';
}

/// "18 Dec 2026", in India time. No intl package (PRD §3.3).
String formatMapDate(DateTime t) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  final ist = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${ist.day} ${months[ist.month - 1]} ${ist.year}';
}

/// Aggregated community rate for one item from `area_prices` (Aaj Ka Bhaav).
class PriceBoardEntry {
  const PriceBoardEntry({
    required this.itemKey,
    required this.displayName,
    required this.minRate,
    required this.maxRate,
    required this.medianRate,
    required this.reportCount,
    required this.latestAt,
  });

  final String itemKey;
  final String displayName;
  final double minRate;
  final double maxRate;
  final double medianRate;
  final int reportCount;
  final DateTime latestAt;

  factory PriceBoardEntry.fromJson(Map<String, Object?> j) => PriceBoardEntry(
    itemKey: j['item_key'] as String,
    displayName: j['display_name'] as String,
    minRate: (j['min_rate'] as num).toDouble(),
    maxRate: (j['max_rate'] as num).toDouble(),
    medianRate: (j['median_rate'] as num).toDouble(),
    reportCount: (j['report_count'] as num).toInt(),
    latestAt: DateTime.parse(j['latest_at'] as String),
  );
}

class ClaimShopResult {
  const ClaimShopResult({required this.claimed, this.reason});
  final bool claimed;
  final String? reason;

  factory ClaimShopResult.fromJson(Map<String, Object?> j) => ClaimShopResult(
    claimed: j['claimed'] as bool,
    reason: j['reason'] as String?,
  );
}

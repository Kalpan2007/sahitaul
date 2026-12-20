// Everything the app asks the Trust Map server. The Supabase version is in
// supabase_trust_map_repository.dart; widget tests use a fake (no network).

import 'map_models.dart';

abstract class TrustMapRepository {
  /// Signs in anonymously the first time (PRD §9.7). Throws [MapOffline].
  Future<void> ensureSignedIn();

  /// Every shop with its totals from `shop_stats` (60 days).
  Future<List<ShopOnMap>> loadShops();

  /// Calls `submit_map_check`. Throws [MapOffline] without internet.
  Future<SubmitResult> submitCheck(MapCheckDraft draft);

  /// Calls `add_shop`.
  Future<AddShopResult> addShop({
    required String name,
    String? area,
    required double lat,
    required double lng,
    required GpsFix user,
    required bool isTest,
    bool force = false,
  });

  /// The signed-in user's own checks, newest first.
  Future<List<MyMapCheck>> myChecks();

  /// Deletes one of the user's own checks.
  Future<void> deleteMyCheck(String id);

  /// Aggregated Aaj Ka Bhaav rates near ([lat], [lng]).
  Future<List<PriceBoardEntry>> loadAreaPrices({
    required double lat,
    required double lng,
  }) async => const [];

  /// Submits one community rate report for Aaj Ka Bhaav.
  Future<void> submitPriceReport({
    required String item,
    required double ratePerKg,
    required double lat,
    required double lng,
    String? area,
    bool isTest = false,
  }) async {}

  /// Claims a PASSING shop and optionally links its UPI ID.
  Future<ClaimShopResult> claimShop({
    required String shopId,
    String? upiId,
  }) async => const ClaimShopResult(claimed: false, reason: 'NOT_SUPPORTED');
}

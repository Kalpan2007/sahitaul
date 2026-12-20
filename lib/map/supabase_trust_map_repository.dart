// Trust Map over Supabase. Uses only the anon key and the user's own
// anonymous session: never the service role key (docs/SUPABASE_SETUP.md).
// All writes go through the database functions submit_map_check and
// add_shop; deletes are limited to the user's own rows by RLS.

import 'package:supabase_flutter/supabase_flutter.dart';

import 'map_models.dart';
import 'trust_map_repository.dart';

/// Read from `--dart-define`. Empty when the map is not set up.
const supabaseUrl = String.fromEnvironment('SUPABASE_URL');
const supabaseAnonKey = String.fromEnvironment('SUPABASE_ANON_KEY');

bool get trustMapConfigured =>
    supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;

class SupabaseTrustMapRepository implements TrustMapRepository {
  SupabaseTrustMapRepository(this._client);
  final SupabaseClient _client;

  /// Runs [call], turning network failures into [MapOffline].
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on PostgrestException catch (e) {
      throw MapServerError(e.message);
    } on AuthRetryableFetchException catch (e) {
      throw MapOffline(e);
    } on AuthException catch (e) {
      throw MapServerError(e.message);
    } on MapOffline {
      rethrow;
    } catch (e) {
      // SocketException, ClientException, TimeoutException …
      throw MapOffline(e);
    }
  }

  @override
  Future<void> ensureSignedIn() => _guard(() async {
    if (_client.auth.currentSession != null) return;
    await _client.auth.signInAnonymously();
  });

  @override
  Future<List<ShopOnMap>> loadShops() => _guard(() async {
    await ensureSignedIn();
    final shops = await _client
        .from('shops')
        .select('id, name, area, lat, lng, is_test, upi_id, claimed_at');
    final stats = await _client.rpc<List<dynamic>>('shop_stats');
    final byId = {for (final s in stats) (s as Map)['shop_id'] as String: s};
    return [
      for (final s in shops)
        ShopOnMap.fromJson({...s, ...?_statsFields(byId[s['id']])}),
    ];
  });

  static Map<String, Object?>? _statsFields(Map<dynamic, dynamic>? s) =>
      s == null
      ? null
      : {
          'distinct_users': s['distinct_users'],
          'green': s['green'],
          'yellow': s['yellow'],
          'red': s['red'],
          'red_users': s['red_users'],
          'latest_check_at': s['latest_check_at'],
        };

  @override
  Future<SubmitResult> submitCheck(MapCheckDraft d) => _guard(() async {
    await ensureSignedIn();
    final r = await _client.rpc<Map<String, dynamic>>(
      'submit_map_check',
      params: {
        'p_shop_id': d.shopId,
        'p_phone_g': d.phoneG,
        'p_a_g': d.aG,
        'p_g_g': d.gG,
        'p_t_g': d.tG,
        'p_step_g': d.stepG,
        'p_confirmed': d.confirmed,
        'p_lat': d.fix.lat,
        'p_lng': d.fix.lng,
        'p_accuracy_m': d.fix.accuracyM,
        'p_checked_at': d.checkedAt.toUtc().toIso8601String(),
      },
    );
    return SubmitResult.fromJson(r);
  });

  @override
  Future<AddShopResult> addShop({
    required String name,
    String? area,
    required double lat,
    required double lng,
    required GpsFix user,
    required bool isTest,
    bool force = false,
  }) => _guard(() async {
    await ensureSignedIn();
    final r = await _client.rpc<Map<String, dynamic>>(
      'add_shop',
      params: {
        'p_name': name,
        'p_lat': lat,
        'p_lng': lng,
        'p_user_lat': user.lat,
        'p_user_lng': user.lng,
        'p_accuracy_m': user.accuracyM,
        'p_area': area,
        'p_is_test': isTest,
        'p_force': force,
      },
    );
    return AddShopResult.fromJson(r);
  });

  @override
  Future<List<MyMapCheck>> myChecks() => _guard(() async {
    await ensureSignedIn();
    // RLS returns only this user's rows.
    final rows = await _client
        .from('map_checks')
        .select('id, status, counted, checked_at, shops(name)')
        .order('checked_at', ascending: false);
    return [
      for (final r in rows)
        MyMapCheck(
          id: r['id'] as String,
          shopName: ((r['shops'] as Map?)?['name'] as String?) ?? '',
          status: r['status'] as String,
          counted: r['counted'] as bool,
          checkedAt: DateTime.parse(r['checked_at'] as String),
        ),
    ];
  });

  @override
  Future<void> deleteMyCheck(String id) => _guard(() async {
    await _client.from('map_checks').delete().eq('id', id);
  });

  @override
  Future<List<PriceBoardEntry>> loadAreaPrices({
    required double lat,
    required double lng,
  }) => _guard(() async {
    await ensureSignedIn();
    final rows = await _client.rpc<List<dynamic>>(
      'area_prices',
      params: {'p_lat': lat, 'p_lng': lng},
    );
    return [
      for (final r in rows)
        PriceBoardEntry.fromJson(Map<String, Object?>.from(r as Map)),
    ];
  });

  @override
  Future<void> submitPriceReport({
    required String item,
    required double ratePerKg,
    required double lat,
    required double lng,
    String? area,
    bool isTest = false,
  }) => _guard(() async {
    await ensureSignedIn();
    await _client.rpc<Map<String, dynamic>>(
      'submit_price_report',
      params: {
        'p_item': item,
        'p_rate_per_kg': ratePerKg,
        'p_lat': lat,
        'p_lng': lng,
        'p_area': area,
        'p_is_test': isTest,
      },
    );
  });

  @override
  Future<ClaimShopResult> claimShop({required String shopId, String? upiId}) =>
      _guard(() async {
        await ensureSignedIn();
        final r = await _client.rpc<Map<String, dynamic>>(
          'claim_shop',
          params: {'p_shop_id': shopId, 'p_upi_id': upiId},
        );
        return ClaimShopResult.fromJson(r);
      });
}

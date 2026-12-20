// TESTING.md §5, Trust Map rows. Fake repository and fake GPS: no network.

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/trust_map_rules.dart';
import 'package:sahitaul/data/app_store.dart';
import 'package:sahitaul/map/location_source.dart';
import 'package:sahitaul/map/map_models.dart';
import 'package:sahitaul/map/map_sync.dart';
import 'package:sahitaul/map/trust_map_repository.dart';
import 'package:sahitaul/ui/map/map_widgets.dart';

import 'helpers.dart';

const shopLat = 21.2380;
const shopLng = 72.8890;

/// Metres north of the shop, in degrees of latitude.
double north(double m) => m / 111194.92664455873;

class FakeTrustMapRepository implements TrustMapRepository {
  FakeTrustMapRepository({List<ShopOnMap>? shops, List<MyMapCheck>? mine})
    : shops = shops ?? [],
      mine = mine ?? [];

  bool online = true;
  List<ShopOnMap> shops;
  List<MyMapCheck> mine;
  final submitted = <MapCheckDraft>[];
  final deleted = <String>[];
  final priceReports = <PriceBoardEntry>[];
  final submittedPrices = <(String, double)>[];
  final claimedShops = <(String, String?)>[];
  int signIns = 0;

  void _net() {
    if (!online) throw const MapOffline('fake network off');
  }

  @override
  Future<void> ensureSignedIn() async {
    _net();
    signIns++;
  }

  @override
  Future<List<ShopOnMap>> loadShops() async {
    _net();
    return shops;
  }

  @override
  Future<SubmitResult> submitCheck(MapCheckDraft draft) async {
    _net();
    submitted.add(draft);
    return const SubmitResult(accepted: true, counted: true, status: 'GREEN');
  }

  @override
  Future<AddShopResult> addShop({
    required String name,
    String? area,
    required double lat,
    required double lng,
    required GpsFix user,
    required bool isTest,
    bool force = false,
  }) async {
    _net();
    return const AddShopResult(created: true, shopId: 'new');
  }

  @override
  Future<List<MyMapCheck>> myChecks() async {
    _net();
    return List.of(mine);
  }

  @override
  Future<void> deleteMyCheck(String id) async {
    _net();
    deleted.add(id);
    mine.removeWhere((c) => c.id == id);
  }

  @override
  Future<List<PriceBoardEntry>> loadAreaPrices({
    required double lat,
    required double lng,
  }) async {
    _net();
    return List.of(priceReports);
  }

  @override
  Future<void> submitPriceReport({
    required String item,
    required double ratePerKg,
    required double lat,
    required double lng,
    String? area,
    bool isTest = false,
  }) async {
    _net();
    submittedPrices.add((item, ratePerKg));
    final key = item.trim().toLowerCase();
    final idx = priceReports.indexWhere((e) => e.itemKey == key);
    if (idx < 0) {
      priceReports.add(
        PriceBoardEntry(
          itemKey: key,
          displayName: item.trim(),
          minRate: ratePerKg,
          maxRate: ratePerKg,
          medianRate: ratePerKg,
          reportCount: 1,
          latestAt: DateTime.utc(2026, 12, 20),
        ),
      );
    } else {
      final old = priceReports[idx];
      priceReports[idx] = PriceBoardEntry(
        itemKey: key,
        displayName: old.displayName,
        minRate: ratePerKg < old.minRate ? ratePerKg : old.minRate,
        maxRate: ratePerKg > old.maxRate ? ratePerKg : old.maxRate,
        medianRate: (old.medianRate + ratePerKg) / 2,
        reportCount: old.reportCount + 1,
        latestAt: DateTime.utc(2026, 12, 20),
      );
    }
  }

  @override
  Future<ClaimShopResult> claimShop({
    required String shopId,
    String? upiId,
  }) async {
    _net();
    claimedShops.add((shopId, upiId));
    final idx = shops.indexWhere((s) => s.shop.id == shopId);
    if (idx < 0) {
      return const ClaimShopResult(claimed: false, reason: 'SHOP_NOT_FOUND');
    }
    final old = shops[idx];
    shops[idx] = ShopOnMap(
      shop: Shop(
        id: old.shop.id,
        name: old.shop.name,
        area: old.shop.area,
        lat: old.shop.lat,
        lng: old.shop.lng,
        isTest: old.shop.isTest,
        upiId: upiId,
        isClaimed: true,
      ),
      stats: old.stats,
      latestCheckAt: old.latestCheckAt,
    );
    return const ClaimShopResult(claimed: true);
  }
}

class FakeLocation implements LocationSource {
  FakeLocation(this.fix);
  GpsFix fix;
  @override
  Future<GpsFix> current() async => fix;
}

/// Tiles that never touch the network.
class BlankTileProvider extends TileProvider {
  static final _png = Uint8List.fromList(const [
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, //
    0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00,
    0x0A, 0x49, 0x44, 0x41, 0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
    0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ]);

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) =>
      MemoryImage(_png);
}

ShopOnMap shopOnMap(
  String id, {
  double dLat = 0,
  int users = 5,
  int green = 5,
  int yellow = 0,
  int red = 0,
  int redUsers = 0,
  bool isTest = false,
  DateTime? latest,
}) => ShopOnMap(
  shop: Shop(
    id: id,
    name: 'Shop $id',
    area: 'Market',
    lat: shopLat + dLat,
    lng: shopLng,
    isTest: isTest,
  ),
  stats: ShopStats(
    distinctUsers: users,
    green: green,
    yellow: yellow,
    red: red,
    redUsers: redUsers,
  ),
  latestCheckAt: latest ?? DateTime.utc(2026, 12, 18, 6),
);

class MapRig {
  MapRig({List<ShopOnMap>? shops, List<MyMapCheck>? mine, GpsFix? fix})
    : repo = FakeTrustMapRepository(shops: shops, mine: mine),
      location = FakeLocation(
        fix ?? const GpsFix(lat: shopLat, lng: shopLng, accuracyM: 10),
      );

  final FakeTrustMapRepository repo;
  final FakeLocation location;
  final store = MemoryStore();

  TrustMapServices get services => TrustMapServices(
    repo: repo,
    location: location,
    tileProviderFactory: BlankTileProvider.new,
  );

  Future<void> start(WidgetTester tester) =>
      startApp(tester, phoneGrams: 210, trustMap: services, store: store);
}

/// Green scale check, ending on the result screen.
Future<void> greenCheck(WidgetTester tester) =>
    runScaleCheck(tester, '210', '1000', '1210');

void main() {
  testWidgets('map hidden when Supabase is not configured', (tester) async {
    await startApp(tester, phoneGrams: 210);
    expect(find.byKey(const Key('home_trust_map')), findsNothing);
    await greenCheck(tester);
    expect(find.byKey(const Key('add_to_map')), findsNothing);
    await tapKey(tester, 'result_save');
    await tapKey(tester, 'result_done');
    await tapKey(tester, 'open_history');
    expect(find.byKey(const Key('tab_map_checks')), findsNothing);
  });

  testWidgets('map labels: icon and text on every marker', (tester) async {
    final rig = MapRig(
      shops: [
        shopOnMap('p', dLat: north(0)),
        shopOnMap('m', dLat: north(150), green: 3, yellow: 2),
        shopOnMap('d', dLat: north(300), green: 2, red: 3, redUsers: 3),
        shopOnMap('n', dLat: north(-150), users: 2, green: 2),
      ],
    );
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    expect(rig.repo.signIns, greaterThan(0));

    const want = {
      'p': TrustLabel.passing,
      'm': TrustLabel.mixed,
      'd': TrustLabel.differences,
      'n': TrustLabel.notEnough,
    };
    for (final MapEntry(key: id, value: label) in want.entries) {
      final marker = find.byKey(Key('marker_$id'));
      expect(marker, findsOneWidget, reason: id);
      expect(
        find.descendant(of: marker, matching: find.text(label.text)),
        findsOneWidget,
        reason: id,
      );
      expect(
        find.descendant(of: marker, matching: find.byIcon(trustIcon(label))),
        findsOneWidget,
        reason: id,
      );
    }
    expect(find.byKey(const Key('osm_attribution')), findsOneWidget);
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  testWidgets('list toggle sorts shops by distance', (tester) async {
    final rig = MapRig(
      shops: [
        shopOnMap('far', dLat: north(500)),
        shopOnMap('near', dLat: north(20)),
      ],
    );
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tapKey(tester, 'map_list_toggle');
    final near = tester.getTopLeft(find.byKey(const Key('shop_row_near')));
    final far = tester.getTopLeft(find.byKey(const Key('shop_row_far')));
    expect(near.dy, lessThan(far.dy));
    expect(find.text('20 m'), findsOneWidget);
    expect(find.text('500 m'), findsOneWidget);
  });

  testWidgets('shop card', (tester) async {
    final rig = MapRig(shops: [shopOnMap('p', green: 6, yellow: 1, users: 5)]);
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tapKey(tester, 'marker_p');

    final card = find.byKey(const Key('shop_card'));
    expect(card, findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.text('Passed customer checks')),
      findsOneWidget,
    );
    expect(find.text('6 of 7 checks passed'), findsOneWidget);
    expect(find.text('Latest check: 18 Dec 2026'), findsOneWidget);
    expect(
      find.text(
        'Based on customer checks with SahiTaul. Not an official inspection.',
      ),
      findsOneWidget,
    );
    expect(find.byKey(const Key('shop_check_scale')), findsOneWidget);
  });

  testWidgets('check this shop: the check goes to that shop', (tester) async {
    final rig = MapRig(
      shops: [
        shopOnMap('p'),
        shopOnMap('q', dLat: north(30)),
      ],
    );
    rig.store.settings[MapSync.consentKey] = '1';
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tapKey(tester, 'marker_q');
    await tapKey(tester, 'shop_check_scale');
    await tapKey(tester, 'scale_next'); // Start
    await runScaleCheck(tester, '210', '1000', '1210', fromHome: false);
    expect(find.textContaining('Shop q'), findsOneWidget);
    await tapKey(tester, 'add_to_map');
    expect(rig.repo.submitted.single.shopId, 'q');
    expect(find.text('Added to the Trust Map.'), findsOneWidget);
  });

  testWidgets('share consent: "Not now" sends nothing', (tester) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    await rig.start(tester);
    await greenCheck(tester);
    await tapKey(tester, 'add_to_map');

    expect(find.byKey(const Key('consent_dialog')), findsOneWidget);
    expect(
      find.text(
        "Your check's readings and the shop will be shared on the map. "
        'Your name and location are never shared.',
      ),
      findsOneWidget,
    );
    await tapKey(tester, 'consent_not_now');
    expect(find.byKey(const Key('consent_dialog')), findsNothing);
    expect(rig.repo.submitted, isEmpty);
    expect(rig.store.settings[MapSync.consentKey], isNull);

    // Share: asked once, then the check is sent with raw readings only.
    await tapKey(tester, 'add_to_map');
    await tapKey(tester, 'consent_share');
    await tapKey(tester, 'add_check_confirm');
    final sent = rig.repo.submitted.single;
    expect(sent.shopId, 'p');
    expect((sent.phoneG, sent.aG, sent.gG, sent.tG), (210, 210, 1000, 1210));
    expect(find.text('Added to the Trust Map.'), findsOneWidget);
    expect(find.byKey(const Key('add_to_map')), findsNothing);
  });

  testWidgets('too far: 150 m from the shop sends nothing', (tester) async {
    final rig = MapRig(
      shops: [shopOnMap('p')],
      fix: GpsFix(lat: shopLat + north(150), lng: shopLng, accuracyM: 10),
    );
    rig.store.settings[MapSync.consentKey] = '1';
    await rig.start(tester);
    await greenCheck(tester);
    await tapKey(tester, 'add_to_map');
    expect(
      find.text('You need to be at the shop to add a check.'),
      findsOneWidget,
    );
    expect(rig.repo.submitted, isEmpty);
  });

  testWidgets(
    'pick shop: shows shops within 100 m nearest first, lets user choose another',
    (tester) async {
      final rig = MapRig(
        shops: [
          shopOnMap('farther', dLat: north(50)),
          shopOnMap('near', dLat: north(10)),
          shopOnMap('outside', dLat: north(150)),
        ],
      );
      rig.store.settings[MapSync.consentKey] = '1';
      await rig.start(tester);
      await greenCheck(tester);
      await tapKey(tester, 'add_to_map');

      expect(find.byKey(const Key('pick_shop_dialog')), findsOneWidget);
      expect(find.byKey(const Key('pick_near')), findsOneWidget);
      expect(find.byKey(const Key('pick_farther')), findsOneWidget);
      expect(find.byKey(const Key('pick_outside')), findsNothing);

      // Nearest first.
      final nearY = tester.getTopLeft(find.byKey(const Key('pick_near'))).dy;
      final fartherY = tester
          .getTopLeft(find.byKey(const Key('pick_farther')))
          .dy;
      expect(nearY, lessThan(fartherY));

      // Nearest pre-selected.
      expect(
        find.descendant(
          of: find.byKey(const Key('pick_near')),
          matching: find.byIcon(Icons.radio_button_checked_rounded),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('pick_farther')),
          matching: find.byIcon(Icons.radio_button_off_rounded),
        ),
        findsOneWidget,
      );

      // Choose the other shop and confirm.
      await tapKey(tester, 'pick_farther');
      await tapKey(tester, 'add_check_confirm');
      expect(rig.repo.submitted.single.shopId, 'farther');
      expect(find.text('Added to the Trust Map.'), findsOneWidget);
    },
  );

  testWidgets('poor GPS accuracy sends nothing', (tester) async {
    final rig = MapRig(
      shops: [shopOnMap('p')],
      fix: const GpsFix(lat: shopLat, lng: shopLng, accuracyM: 80),
    );
    rig.store.settings[MapSync.consentKey] = '1';
    await rig.start(tester);
    await greenCheck(tester);
    await tapKey(tester, 'add_to_map');
    expect(
      find.text(
        'Location is not accurate. Move near a window or outside and try again.',
      ),
      findsOneWidget,
    );
    expect(rig.repo.submitted, isEmpty);
  });

  testWidgets('offline queue: sent when the network returns', (tester) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    rig.store.settings[MapSync.consentKey] = '1';
    await rig.start(tester);
    // Open the map once while online, so the shop is known offline.
    await tapKey(tester, 'home_trust_map');
    await tester.pageBack();
    await tester.pumpAndSettle();

    rig.repo.online = false;
    await greenCheck(tester);
    await tapKey(tester, 'add_to_map');
    await tapKey(tester, 'add_check_confirm');
    expect(find.text("Will be added when you're online."), findsOneWidget);
    expect(rig.repo.submitted, isEmpty);
    expect(rig.store.pending, hasLength(1));

    rig.repo.online = true;
    await tester.pump(const Duration(minutes: 5));
    await tester.pumpAndSettle();
    expect(rig.repo.submitted, hasLength(1));
    expect(rig.repo.submitted.single.shopId, 'p');
    expect(rig.store.pending, isEmpty);
  });

  testWidgets('offline queue: retried at most 5 times', (tester) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    rig.store.settings[MapSync.consentKey] = '1';
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tester.pageBack();
    await tester.pumpAndSettle();
    rig.repo.online = false;
    await greenCheck(tester);
    await tapKey(tester, 'add_to_map');
    await tapKey(tester, 'add_check_confirm');

    for (var i = 0; i < 7; i++) {
      await tester.pump(const Duration(minutes: 5));
    }
    expect(rig.store.pending.single.tries, MapSync.maxTries);
    rig.repo.online = true;
    await tester.pump(const Duration(minutes: 5));
    expect(rig.repo.submitted, isEmpty, reason: 'no 6th automatic try');
  });

  testWidgets('map without internet', (tester) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    rig.repo.online = false;
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    expect(
      find.text('Map needs internet. Your checks still work.'),
      findsOneWidget,
    );
    expect(find.byType(FlutterMap), findsNothing);
  });

  testWidgets('test shop tag', (tester) async {
    final rig = MapRig(
      shops: [
        shopOnMap('t', isTest: true),
        shopOnMap('r', dLat: north(150)),
      ],
    );
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    expect(
      find.descendant(
        of: find.byKey(const Key('marker_t')),
        matching: find.text('Test'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('marker_r')),
        matching: find.text('Test'),
      ),
      findsNothing,
    );
    await tapKey(tester, 'marker_t');
    expect(
      find.descendant(
        of: find.byKey(const Key('shop_card')),
        matching: find.byKey(const Key('test_tag')),
      ),
      findsOneWidget,
    );
  });

  testWidgets('delete my check', (tester) async {
    final rig = MapRig(
      mine: [
        MyMapCheck(
          id: 'c1',
          shopName: 'Shop p',
          status: 'GREEN',
          counted: true,
          checkedAt: DateTime.utc(2026, 12, 18, 6),
        ),
      ],
    );
    await rig.start(tester);
    await tapKey(tester, 'open_history');
    await tapKey(tester, 'tab_map_checks');
    expect(find.byKey(const Key('my_check_c1')), findsOneWidget);
    await tapKey(tester, 'delete_c1');
    expect(rig.repo.deleted, ['c1']);
    expect(find.byKey(const Key('my_check_c1')), findsNothing);
  });

  testWidgets('add shop: name checked, then created', (tester) async {
    final rig = MapRig();
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tapKey(tester, 'map_add_shop');
    await tester.enterText(find.byKey(const Key('shop_name')), 'R');
    await tapKey(tester, 'add_shop_save');
    expect(find.text('Shop name must be 2 to 60 letters.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('shop_name')), 'Ramesh Sabzi');
    await tapKey(tester, 'add_shop_save');
    expect(find.byKey(const Key('add_shop_save')), findsNothing);
  });

  testWidgets('no banned words on map screens', (tester) async {
    final rig = MapRig(
      shops: [
        shopOnMap('p'),
        shopOnMap('m', dLat: north(150), green: 3, yellow: 2),
        shopOnMap('d', dLat: north(300), green: 2, red: 3, redUsers: 3),
        shopOnMap('n', dLat: north(-150), users: 2, green: 2, isTest: true),
      ],
      mine: [
        MyMapCheck(
          id: 'c1',
          shopName: 'Shop d',
          status: 'RED',
          counted: false,
          checkedAt: DateTime.utc(2026, 12, 18),
        ),
      ],
    );
    final seen = <String>[];
    void collect() => seen.addAll(allText(tester));

    await rig.start(tester);
    collect();
    await tapKey(tester, 'home_trust_map');
    collect();
    for (final id in ['p', 'm', 'd', 'n']) {
      await tapKey(tester, 'marker_$id');
      collect();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
    }
    await tapKey(tester, 'map_list_toggle');
    collect();
    await tapKey(tester, 'map_add_shop');
    collect();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await runScaleCheck(tester, '230', '1100', '1330');
    await tapKey(tester, 'skip_second_test');
    await tapKey(tester, 'add_to_map');
    collect();
    await tapKey(tester, 'consent_share');
    collect();
    await tapKey(tester, 'add_check_confirm');
    collect();
    await tapKey(tester, 'result_save');
    await tapKey(tester, 'result_done');
    await tapKey(tester, 'open_history');
    await tapKey(tester, 'tab_map_checks');
    collect();

    expect(seen, isNotEmpty);
    for (final text in seen) {
      final lower = text.toLowerCase();
      for (final banned in ['fraud', 'cheat', 'dishonest']) {
        expect(lower.contains(banned), isFalse, reason: text);
      }
    }
  });

  testWidgets('Aaj Ka Bhaav: view local rates, validate and add a rate', (
    tester,
  ) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    rig.repo.priceReports.add(
      PriceBoardEntry(
        itemKey: 'tomato',
        displayName: 'Tomato',
        minRate: 35,
        maxRate: 45,
        medianRate: 40,
        reportCount: 4,
        latestAt: DateTime.utc(2026, 12, 20),
      ),
    );
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');
    await tapKey(tester, 'map_bhaav_toggle');

    expect(find.byKey(const Key('bhaav_list')), findsOneWidget);
    expect(find.text('Tomato'), findsOneWidget);
    expect(find.text('₹35–₹45/kg · typical ₹40'), findsOneWidget);
    expect(find.text('4 reports'), findsOneWidget);

    await tapKey(tester, 'add_bhaav_rate');
    expect(find.byKey(const Key('add_bhaav_dialog')), findsOneWidget);

    // Invalid rate shows error.
    await tester.enterText(find.byKey(const Key('bhaav_item_field')), 'Onion');
    await tester.enterText(find.byKey(const Key('bhaav_rate_field')), '0');
    await tapKey(tester, 'bhaav_submit');
    expect(
      find.text('Rate must be between ₹1 and ₹10,000 per kg.'),
      findsOneWidget,
    );

    // Valid rate submits and updates list.
    await tester.enterText(find.byKey(const Key('bhaav_rate_field')), '30');
    await tapKey(tester, 'bhaav_submit');
    expect(rig.repo.submittedPrices, contains(('Onion', 30.0)));
    expect(find.text('Onion'), findsOneWidget);
    expect(find.text('₹30/kg'), findsOneWidget);
  });

  testWidgets('saving a bill with an item shares rate to Aaj Ka Bhaav', (
    tester,
  ) async {
    final rig = MapRig(shops: [shopOnMap('p')]);
    await rig.start(tester);
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '1000');
    await enterValue(tester, 'bill_rate', '45');
    await tester.enterText(find.byKey(const Key('bill_item')), 'Aloo');
    await tapKey(tester, 'save_bill');

    expect(rig.repo.submittedPrices, contains(('Aloo', 45.0)));
  });

  testWidgets('Verified badge, Claim Shop, and Neighbourhood Summary filter', (
    tester,
  ) async {
    final rig = MapRig(
      shops: [
        shopOnMap('p', users: 5, green: 5),
        shopOnMap('n', dLat: north(30), users: 2, green: 2),
      ],
    );
    await rig.start(tester);
    await tapKey(tester, 'home_trust_map');

    // Neighbourhood summary shows both shops and total checks.
    expect(find.byKey(const Key('neighbourhood_summary')), findsOneWidget);
    expect(
      find.text('1 of 2 shops passing · 7 customer checks'),
      findsOneWidget,
    );

    // Filter to Verified only in List view.
    await tapKey(tester, 'map_list_toggle');
    expect(find.byKey(const Key('shop_row_p')), findsOneWidget);
    expect(find.byKey(const Key('shop_row_n')), findsOneWidget);
    await tapKey(tester, 'filter_verified');
    expect(find.byKey(const Key('shop_row_p')), findsOneWidget);
    expect(find.byKey(const Key('shop_row_n')), findsNothing);

    // Open passing shop -> shows Verified badge + Claim Shop + Share Shop.
    await tapKey(tester, 'shop_row_p');
    expect(find.byKey(const Key('verified_badge')), findsOneWidget);
    expect(find.byKey(const Key('share_shop_button')), findsOneWidget);
    expect(find.byKey(const Key('claim_shop_button')), findsOneWidget);

    await tapKey(tester, 'claim_shop_button');
    expect(find.byKey(const Key('claim_shop_dialog')), findsOneWidget);
    await tester.enterText(find.byKey(const Key('claim_upi_field')), 'bad-upi');
    await tapKey(tester, 'claim_shop_confirm');
    expect(find.text('Enter a valid UPI ID (e.g. name@bank).'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('claim_upi_field')),
      'shopp@okaxis',
    );
    await tapKey(tester, 'claim_shop_confirm');
    expect(rig.repo.claimedShops, contains(('p', 'shopp@okaxis')));
  });
}

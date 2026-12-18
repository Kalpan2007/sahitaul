// TESTING.md §3.7 — who can add a map check, and distance (PRD §9.5).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/trust_map_rules.dart';

import 'fixture_utils.dart';

const fixturePath = 'test/fixtures/map_eligibility_cases.json';

/// A point [metres] north of (lat, lng).
double northBy(double lat, double metres) => lat + metres / 111194.92664455873;

void main() {
  group('distance (haversine)', () {
    test('same point → 0 m', () {
      expect(distanceM(21.2380, 72.8890, 21.2380, 72.8890), 0);
    });
    test('0.001° of latitude → about 111.2 m', () {
      expect(
        distanceM(21.2380, 72.8890, 21.2390, 72.8890),
        closeTo(111.2, 0.1),
      );
    });
    test('0.0005° of latitude → about 55.6 m', () {
      expect(distanceM(21.2380, 72.8890, 21.2385, 72.8890), closeTo(55.6, 0.1));
    });
    test('symmetric', () {
      expect(
        distanceM(21.2, 72.8, 21.3, 72.9),
        closeTo(distanceM(21.3, 72.9, 21.2, 72.8), 1e-6),
      );
    });
  });

  group('eligibility', () {
    const shopLat = 21.2380, shopLng = 72.8890;
    MapEligibility at(
      double metres, {
      double accuracy = 10,
      int submissionsToday = 0,
      bool countedToday = false,
    }) => checkEligibility(
      userLat: northBy(shopLat, metres),
      userLng: shopLng,
      shopLat: shopLat,
      shopLng: shopLng,
      accuracyM: accuracy,
      submissionsToday: submissionsToday,
      alreadyCountedToday: countedToday,
    );

    test('valid check at the shop is accepted and counted', () {
      final e = at(20);
      expect(e.eligible, isTrue);
      expect(e.counted, isTrue);
      expect(e.reason, isNull);
      expect(e.distanceM, closeTo(20, 0.5));
    });
    test('accuracy 50 m passes, 80 m fails', () {
      expect(at(10, accuracy: 50).eligible, isTrue);
      final e = at(10, accuracy: 80);
      expect(e.eligible, isFalse);
      expect(e.reason, MapCheckReason.gpsNotAccurate);
      expect(
        e.reason!.message,
        'Location is not accurate. Move near a window or outside and try again.',
      );
    });
    test('100 m passes, 150 m is too far', () {
      expect(at(99.9).eligible, isTrue);
      final e = at(150);
      expect(e.eligible, isFalse);
      expect(e.reason, MapCheckReason.tooFarFromShop);
      expect(e.reason!.message, 'You need to be at the shop to add a check.');
      expect(e.distanceM, closeTo(150, 0.5));
    });
    test('20 submissions are allowed; the 21st is refused', () {
      expect(at(10, submissionsToday: 19).eligible, isTrue);
      final e = at(10, submissionsToday: 20);
      expect(e.eligible, isFalse);
      expect(e.reason, MapCheckReason.dailyLimit);
    });
    test('second check at the same shop the same day: saved, not counted', () {
      final e = at(10, countedToday: true);
      expect(e.eligible, isTrue);
      expect(e.counted, isFalse);
      expect(e.reason, MapCheckReason.alreadyCountedToday);
    });
  });

  group('India day', () {
    test('a day starts at 00:00 IST (18:30 UTC the day before)', () {
      expect(indiaDay(DateTime.utc(2026, 3, 1, 18, 29)), '2026-03-01');
      expect(indiaDay(DateTime.utc(2026, 3, 1, 18, 30)), '2026-03-02');
    });
  });

  final file = File(fixturePath);
  if (!file.existsSync()) {
    test(
      'map eligibility golden cases',
      () {},
      skip: '$fixturePath is missing (AUDIT.md E4)',
    );
    return;
  }
  final cases = fixtureCases(jsonDecode(file.readAsStringSync()));
  for (final (i, c) in cases.indexed) {
    final name = (c['name'] ?? c['id'] ?? 'case $i').toString();
    test('fixture: $name', () {
      final input = c.containsKey('input') ? asMap(c['input']) : c;
      final expected = c.containsKey('expected') ? asMap(c['expected']) : c;
      double d(List<String> k) => (valueAt(input, k) as num).toDouble();
      final e = checkEligibility(
        userLat: d(['userLat', 'user_lat']),
        userLng: d(['userLng', 'user_lng', 'userLon', 'user_lon']),
        shopLat: d(['shopLat', 'shop_lat']),
        shopLng: d(['shopLng', 'shop_lng', 'shopLon', 'shop_lon']),
        accuracyM: d(['accuracyM', 'accuracy_m', 'accuracy']),
        submissionsToday:
            (valueAt(input, [
                      'submissionsToday',
                      'submissions_today',
                      'submittedToday',
                      'submitted_today',
                    ])
                    as num?)
                ?.toInt() ??
            0,
        alreadyCountedToday:
            valueAt(input, [
                  'alreadyCountedToday',
                  'already_counted_today',
                  'countedToday',
                  'counted_today',
                ])
                as bool? ??
            false,
      );
      expect(e.eligible, valueAt(expected, ['eligible']));
      final expectedCounted = valueAt(expected, ['counted']);
      if (expectedCounted != null) {
        expect(e.counted, expectedCounted);
      } else {
        expect(e.counted, isFalse);
      }
      expect(e.reason?.code, valueAt(expected, ['reason']));
      final dist = numAt(expected, ['distanceM', 'distance_m']);
      if (dist != null) expect(e.distanceM, closeTo(dist, 0.5));
    });
  }
}

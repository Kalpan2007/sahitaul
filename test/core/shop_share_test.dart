import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/shop_share.dart';
import 'package:sahitaul/core/trust_map_rules.dart';

void main() {
  group('isSahiTaulVerified', () {
    test('true only when trustLabel is PASSING', () {
      expect(
        isSahiTaulVerified(
          const ShopStats(
            distinctUsers: 5,
            green: 5,
            yellow: 0,
            red: 0,
            redUsers: 0,
          ),
        ),
        isTrue,
      );
      expect(
        isSahiTaulVerified(
          const ShopStats(
            distinctUsers: 4,
            green: 4,
            yellow: 0,
            red: 0,
            redUsers: 0,
          ),
        ),
        isFalse,
      );
      expect(
        isSahiTaulVerified(
          const ShopStats(
            distinctUsers: 6,
            green: 3,
            yellow: 3,
            red: 0,
            redUsers: 0,
          ),
        ),
        isFalse,
      );
    });
  });

  group('buildShopShareText', () {
    test(
      'includes SahiTaul Verified for passing shops and no banned words',
      () {
        final text = buildShopShareText(
          shopName: 'Ramesh Sabzi',
          area: 'Adajan',
          stats: const ShopStats(
            distinctUsers: 6,
            green: 6,
            yellow: 0,
            red: 0,
            redUsers: 0,
          ),
          latestCheckLabel: '20 Dec 2026',
        );
        expect(text, contains('Ramesh Sabzi (Adajan)'));
        expect(text, contains('SahiTaul Verified'));
        expect(text, contains('6 of 6 checks passed'));
        expect(text, contains('20 Dec 2026'));
        expect(text, contains('Not an official inspection'));
        for (final banned in ['fraud', 'cheat', 'dishonest']) {
          expect(text.toLowerCase().contains(banned), isFalse);
        }
      },
    );

    test('uses label text for non-passing shops', () {
      final text = buildShopShareText(
        shopName: 'New Stall',
        stats: const ShopStats(
          distinctUsers: 2,
          green: 2,
          yellow: 0,
          red: 0,
          redUsers: 0,
        ),
      );
      expect(text, contains('Not enough checks yet'));
      expect(text, isNot(contains('SahiTaul Verified')));
    });
  });

  group('summarizeNeighbourhood', () {
    test('handles empty list', () {
      final s = summarizeNeighbourhood(const []);
      expect(s.totalShops, 0);
      expect(s.headline, 'No shops on the map in this area yet.');
    });

    test('counts passing shops and total checks', () {
      final s = summarizeNeighbourhood(const [
        ShopStats(distinctUsers: 5, green: 5, yellow: 0, red: 0, redUsers: 0),
        ShopStats(distinctUsers: 6, green: 6, yellow: 0, red: 0, redUsers: 0),
        ShopStats(distinctUsers: 3, green: 2, yellow: 1, red: 0, redUsers: 0),
      ]);
      expect(s.totalShops, 3);
      expect(s.passingShops, 2);
      expect(s.totalChecks, 14);
      expect(s.headline, '2 of 3 shops passing · 14 customer checks');
    });
  });
}

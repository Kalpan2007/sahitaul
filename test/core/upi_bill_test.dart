import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/core/upi_bill.dart';

void main() {
  group('isValidUpiId', () {
    test('accepts standard UPI VPAs', () {
      expect(isValidUpiId('ramesh@okaxis'), isTrue);
      expect(isValidUpiId('9876543210@ybl'), isTrue);
      expect(isValidUpiId('shop.name-1@okicici'), isTrue);
      expect(isValidUpiId('  ramesh@okaxis  '), isTrue);
    });

    test('rejects invalid UPI VPAs', () {
      expect(isValidUpiId(''), isFalse);
      expect(isValidUpiId('   '), isFalse);
      expect(isValidUpiId('ramesh'), isFalse);
      expect(isValidUpiId('@okaxis'), isFalse);
      expect(isValidUpiId('ramesh@'), isFalse);
      expect(isValidUpiId('ramesh@ok@axis'), isFalse);
      expect(isValidUpiId('ramesh sabzi@okaxis'), isFalse);
      expect(isValidUpiId('ramesh@ok axis'), isFalse);
    });
  });

  group('extractUpiPayee', () {
    test('parses a bare UPI ID', () {
      final p = extractUpiPayee('ramesh@okaxis');
      expect(p, isNotNull);
      expect(p!.pa, 'ramesh@okaxis');
      expect(p.pn, isNull);
    });

    test('parses a upi://pay QR string', () {
      final p = extractUpiPayee(
        'upi://pay?pa=ramesh@okaxis&pn=Ramesh%20Sabzi&am=999&cu=INR',
      );
      expect(p, isNotNull);
      expect(p!.pa, 'ramesh@okaxis');
      expect(p.pn, 'Ramesh Sabzi');
    });

    test('returns null for invalid strings or non-pay UPI URIs', () {
      expect(extractUpiPayee(''), isNull);
      expect(extractUpiPayee('https://example.com'), isNull);
      expect(extractUpiPayee('upi://pay?pn=NoPa'), isNull);
      expect(extractUpiPayee('upi://pay?pa=invalid'), isNull);
    });
  });

  group('buildUpiPayUri', () {
    test('builds valid upi://pay URI with 2-decimal amount', () {
      final uri = buildUpiPayUri(
        pa: 'ramesh@okaxis',
        pn: 'Ramesh Sabzi',
        amountRupees: 44,
        tn: 'Tomato 1.100 kg',
      );
      expect(uri, isNotNull);
      expect(uri!.scheme, 'upi');
      expect(uri.host, 'pay');
      expect(uri.queryParameters['pa'], 'ramesh@okaxis');
      expect(uri.queryParameters['pn'], 'Ramesh Sabzi');
      expect(uri.queryParameters['am'], '44.00');
      expect(uri.queryParameters['cu'], 'INR');
      expect(uri.queryParameters['tn'], 'Tomato 1.100 kg');
    });

    test('rejects invalid VPA or out-of-range amount', () {
      expect(buildUpiPayUri(pa: 'bad', pn: 'Shop', amountRupees: 44), isNull);
      expect(
        buildUpiPayUri(pa: 'ramesh@okaxis', pn: 'Shop', amountRupees: 0),
        isNull,
      );
      expect(
        buildUpiPayUri(pa: 'ramesh@okaxis', pn: 'Shop', amountRupees: -10),
        isNull,
      );
      expect(
        buildUpiPayUri(
          pa: 'ramesh@okaxis',
          pn: 'Shop',
          amountRupees: 100000.01,
        ),
        isNull,
      );
    });

    test('defaults empty payee name to Shop', () {
      final uri = buildUpiPayUri(
        pa: 'ramesh@okaxis',
        pn: '   ',
        amountRupees: 12.5,
      );
      expect(uri, isNotNull);
      expect(uri!.queryParameters['pn'], 'Shop');
      expect(uri.queryParameters['am'], '12.50');
    });
  });

  group('buildDigitalParchi', () {
    test('formats bill receipt with item and shop name', () {
      final text = buildDigitalParchi(
        item: 'Tomato',
        weightGrams: 1100,
        ratePerKg: 40,
        totalRupees: 44,
        shopName: 'Ramesh Sabzi',
      );
      expect(text, contains('Ramesh Sabzi'));
      expect(text, contains('Tomato'));
      expect(text, contains('1.100 kg'));
      expect(text, contains('₹40/kg'));
      expect(text, contains('₹44.00'));
      expect(text, contains('SahiTaul'));
      for (final banned in ['fraud', 'cheat', 'dishonest']) {
        expect(text.toLowerCase().contains(banned), isFalse);
      }
    });

    test('works when item and shopName are omitted', () {
      final text = buildDigitalParchi(
        weightGrams: 250,
        ratePerKg: 360,
        totalRupees: 90,
      );
      expect(text, contains('0.250 kg'));
      expect(text, contains('₹360/kg'));
      expect(text, contains('₹90.00'));
    });
  });
}

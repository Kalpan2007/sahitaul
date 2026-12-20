import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sahitaul/platform/share_and_pay.dart';

import 'helpers.dart';

class FakeShareAndPay extends ShareAndPay {
  bool upiAvailable = true;
  bool shareAvailable = true;
  final launchedUris = <String>[];
  final sharedTexts = <(String, String?)>[];

  @override
  Future<bool> launchUpi(String uri) async {
    launchedUris.add(uri);
    return upiAvailable;
  }

  @override
  Future<bool> shareText(String text, {String? subject}) async {
    sharedTexts.add((text, subject));
    return shareAvailable;
  }
}

void main() {
  testWidgets('Pay via UPI and Share Parchi only show when bill is valid', (
    tester,
  ) async {
    final sharePay = FakeShareAndPay();
    await startApp(tester, phoneGrams: 210, shareAndPay: sharePay);
    await tapKey(tester, 'home_check_bill');

    expect(find.byKey(const Key('pay_upi')), findsNothing);
    expect(find.byKey(const Key('share_parchi')), findsNothing);

    await enterValue(tester, 'bill_weight', '1100');
    await enterValue(tester, 'bill_rate', '40');

    expect(find.byKey(const Key('pay_upi')), findsOneWidget);
    expect(find.byKey(const Key('share_parchi')), findsOneWidget);
  });

  testWidgets('Pay via UPI validates VPA, remembers last ID, launches URI', (
    tester,
  ) async {
    final sharePay = FakeShareAndPay();
    final store = await startApp(
      tester,
      phoneGrams: 210,
      shareAndPay: sharePay,
    );
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '1100');
    await enterValue(tester, 'bill_rate', '40');
    await tester.enterText(find.byKey(const Key('bill_item')), 'Tomato');

    await tapKey(tester, 'pay_upi');
    expect(find.byKey(const Key('upi_dialog')), findsOneWidget);

    // Invalid UPI ID shows error.
    await tester.enterText(find.byKey(const Key('upi_id_field')), 'bad-id');
    await tapKey(tester, 'upi_launch');
    expect(find.text('Enter a valid UPI ID (e.g. name@bank).'), findsOneWidget);
    expect(sharePay.launchedUris, isEmpty);

    // Valid QR string extracts pa and pn.
    await tester.enterText(
      find.byKey(const Key('upi_id_field')),
      'upi://pay?pa=ramesh@okaxis&pn=Ramesh%20Sabzi',
    );
    await tapKey(tester, 'upi_launch');
    expect(sharePay.launchedUris, hasLength(1));
    final uri = Uri.parse(sharePay.launchedUris.single);
    expect(uri.queryParameters['pa'], 'ramesh@okaxis');
    expect(uri.queryParameters['pn'], 'Ramesh Sabzi');
    expect(uri.queryParameters['am'], '44.00');
    expect(uri.queryParameters['cu'], 'INR');
    expect(store.settings['last_upi_id'], 'ramesh@okaxis');

    // Reopening prefills the saved UPI ID.
    await tapKey(tester, 'pay_upi');
    final field = tester.widget<TextField>(
      find.byKey(const Key('upi_id_field')),
    );
    expect(field.controller?.text, 'ramesh@okaxis');
  });

  testWidgets('Pay via UPI shows message when no UPI app is installed', (
    tester,
  ) async {
    final sharePay = FakeShareAndPay()..upiAvailable = false;
    await startApp(tester, phoneGrams: 210, shareAndPay: sharePay);
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '500');
    await enterValue(tester, 'bill_rate', '60');

    await tapKey(tester, 'pay_upi');
    await tester.enterText(find.byKey(const Key('upi_id_field')), 'shop@ybl');
    await tapKey(tester, 'upi_launch');
    expect(find.text('No UPI app found on this phone.'), findsOneWidget);
  });

  testWidgets('Share Parchi shares formatted receipt text', (tester) async {
    final sharePay = FakeShareAndPay();
    await startApp(tester, phoneGrams: 210, shareAndPay: sharePay);
    await tapKey(tester, 'home_check_bill');
    await enterValue(tester, 'bill_weight', '250');
    await enterValue(tester, 'bill_rate', '360');
    await tester.enterText(find.byKey(const Key('bill_item')), 'Paneer');

    await tapKey(tester, 'share_parchi');
    expect(sharePay.sharedTexts, hasLength(1));
    final (text, subject) = sharePay.sharedTexts.single;
    expect(subject, 'SahiTaul Digital Parchi');
    expect(text, contains('Paneer'));
    expect(text, contains('0.250 kg'));
    expect(text, contains('₹360/kg'));
    expect(text, contains('₹90.00'));
  });
}

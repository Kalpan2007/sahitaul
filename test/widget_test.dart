// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures to the widget tree, read text, and verify that the values of widget
// properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:sahitaul/main.dart';

void main() {
  testWidgets('App launches into setup screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SahiTaulApp());
    await tester.pump();

    // The initial route is the setup screen, which shows phone weight entry.
    expect(find.text('Phone Weight (with case)'), findsOneWidget);
  });
}

// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:absensi_pst_babel/main.dart';

void main() {
  testWidgets('App starts and shows splash screen', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const AbsensiApp());

    // Verify that the splash screen text is shown.
    expect(find.text('Sistem Absensi Petugas'), findsOneWidget);

    // Verify the loading indicator is present on the splash screen.
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });
}
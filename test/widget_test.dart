import 'package:doctor_one/features/auth/login_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Login screen renders key elements', (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));

    expect(find.text('Doctor One'), findsOneWidget);
    expect(find.text('Your Personal Medical Workspace'), findsOneWidget);
    expect(find.text('Sign In with Google'), findsOneWidget);
  });
}

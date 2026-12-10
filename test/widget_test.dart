import 'package:flutter_test/flutter_test.dart';

import 'package:beforeclick/main.dart';

void main() {
  testWidgets('BeforeClickApp renders link inspector and onboarding entry',
      (WidgetTester tester) async {
    await tester.pumpWidget(const BeforeClickApp());

    expect(find.text('BeforeClick'), findsOneWidget);
    expect(find.text('Paste or type a website link...'), findsOneWidget);
    expect(find.text('Pin BeforeClick to Share Sheet'), findsOneWidget);
  });
}

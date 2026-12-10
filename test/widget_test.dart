import 'package:flutter_test/flutter_test.dart';

import 'package:beforeclick/main.dart';

void main() {
  testWidgets('BeforeClickApp renders link inspector', (WidgetTester tester) async {
    await tester.pumpWidget(const BeforeClickApp());

    expect(find.text('BeforeClick'), findsOneWidget);
    expect(find.text('Shared or pasted URL'), findsOneWidget);
  });
}

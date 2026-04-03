import 'package:flutter_test/flutter_test.dart';
import 'package:smart_helmet_app/main.dart';

void main() {
  testWidgets('App loads successfully', (WidgetTester tester) async {
    await tester.pumpWidget(const SmartHelmet());

    // Just check app loads (no counter logic)
    expect(find.byType(SmartHelmet), findsOneWidget);
  });
}
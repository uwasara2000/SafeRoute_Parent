import 'package:flutter_test/flutter_test.dart';
import 'package:track_my_kid_app/main.dart';

void main() {
  testWidgets('SafeRoute app smoke test', (WidgetTester tester) async {
    // Build our app and trigger a frame.
    await tester.pumpWidget(const SafeRouteApp());

    // Verify that the splash screen loads with SafeRoute branding.
    expect(find.text('SafeRoute'), findsOneWidget);
    expect(find.text('Every journey, safely connected.'), findsOneWidget);
  });
}

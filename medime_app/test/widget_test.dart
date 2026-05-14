import 'package:flutter_test/flutter_test.dart';
import 'package:medime_app/main.dart';

void main() {
  testWidgets('App smoke test — MediMeApp renders without crashing',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MediMeApp());
  });
}

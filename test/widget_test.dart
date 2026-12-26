import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/main.dart';

void main() {
  testWidgets('ROAD PRO uygulaması açılır', (WidgetTester tester) async {
    await tester.pumpWidget(const RoadProApp());
    expect(find.text('ROAD PRO'), findsWidgets);
    expect(find.text('Telsiz'), findsOneWidget);
    expect(find.text('Harita'), findsOneWidget);
  });
}

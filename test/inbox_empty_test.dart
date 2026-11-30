import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/main.dart';

void main() {
  testWidgets('empty inbox explains how to begin', (tester) async {
    await tester.pumpWidget(const DarklinkApp());
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.text('Add a local message to begin.'), findsOneWidget);
  });
}

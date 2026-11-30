import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/main.dart';

void main() {
  testWidgets('offline demo adds a local message', (tester) async {
    await tester.pumpWidget(const DarklinkApp());
    await tester.enterText(find.widgetWithText(TextField, 'Local message'), 'hello');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('localOnly'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/main.dart';

void main() {
  testWidgets('offline demo adds a local message', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InboxScreen()));
    await tester.enterText(
      find.widgetWithText(TextField, 'Local message'),
      'hello',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('hello'), findsOneWidget);
    expect(find.text('localOnly'), findsOneWidget);
  });

  testWidgets('search filters local messages', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InboxScreen()));
    final composer = find.widgetWithText(TextField, 'Local message');
    await tester.enterText(composer, 'Apple');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(composer, 'Pear');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Search messages'),
      'APPLE',
    );
    await tester.pumpAndSettle();
    expect(find.text('Apple'), findsOneWidget);
    expect(find.text('Pear'), findsNothing);
    await tester.enterText(
      find.widgetWithText(TextField, 'Search messages'),
      'unknown',
    );
    await tester.pumpAndSettle();
    expect(find.text('No matching messages'), findsOneWidget);
  });
}

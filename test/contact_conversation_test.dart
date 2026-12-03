import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/main.dart';

void main() {
  testWidgets('contact threads stay separate', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: InboxScreen()));
    await tester.tap(find.byTooltip('Contacts'));
    await tester.pumpAndSettle();
    for (final name in ['Alice', 'Bob']) {
      await tester.enterText(find.byType(TextFormField).first, name);
      await tester.enterText(find.byType(TextFormField).last, name);
      await tester.tap(find.text('Save contact'));
      await tester.pumpAndSettle();
    }

    Future<void> open(String name) async {
      final action = find.byTooltip('Open conversation with $name');
      await tester.ensureVisible(action);
      await tester.tap(action);
      await tester.pumpAndSettle();
    }

    await open('Alice');
    await tester.enterText(
      find.widgetWithText(TextField, 'Local message'),
      'Alice only',
    );
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(find.text('localOnly'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open('Bob');
    expect(find.text('No messages yet'), findsOneWidget);
    expect(find.text('Alice only'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await open('Alice');
    expect(find.text('Alice only'), findsOneWidget);
  });
}

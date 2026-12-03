import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/main.dart';

void main() {
  testWidgets('contacts survive navigation until the app session ends', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: InboxScreen()));
    final contacts = find.byTooltip('Contacts');
    await tester.tap(contacts);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'local-1');
    await tester.enterText(find.byType(TextFormField).at(1), 'Alice');
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(contacts);
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const MaterialApp(home: InboxScreen()));
    await tester.tap(contacts);
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsNothing);
    expect(find.text('Save contact'), findsOneWidget);
  });
}

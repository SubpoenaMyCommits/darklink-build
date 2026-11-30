import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/contact_repository.dart';
import 'package:notoryx_darklink/ui/contact_model.dart';
import 'package:notoryx_darklink/ui/contact_screen.dart';

import 'contact_repository_test.dart' show MemoryStore;

void main() {
  testWidgets('contact screen saves and removes a local contact', (
    tester,
  ) async {
    final model = ContactModel(ContactRepository(MemoryStore()));
    addTearDown(model.dispose);
    await tester.pumpWidget(MaterialApp(home: ContactScreen(model: model)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(0), 'local-1');
    await tester.enterText(find.byType(TextFormField).at(1), 'Alice');
    await tester.tap(find.text('Save contact'));
    await tester.pumpAndSettle();
    expect(find.text('Alice'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove contact'));
    await tester.pumpAndSettle();
    expect(model.contacts, isEmpty);
  });
}

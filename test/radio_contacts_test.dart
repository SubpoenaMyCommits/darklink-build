import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/ui/radio_contacts.dart';

void main() {
  testWidgets('refreshes and retains the last complete radio list', (
    tester,
  ) async {
    const channel = EventChannel('darklink/radioContacts');
    const commands = MethodChannel('darklink/companion');
    final messenger = tester.binding.defaultBinaryMessenger;
    late MockStreamHandlerEventSink sink;
    messenger.setMockStreamHandler(
      channel,
      MockStreamHandler.inline(
        onListen: (_, events) {
          sink = events;
        },
      ),
    );
    final calls = <String>[];
    messenger.setMockMethodCallHandler(commands, (call) async {
      calls.add(call.method);
      return null;
    });
    addTearDown(() {
      messenger.setMockMethodCallHandler(commands, null);
      messenger.setMockStreamHandler(channel, null);
    });
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: RadioContacts())),
    );
    await tester.pump();
    sink.success({'connected': true, 'contacts': []});
    await tester.pump();
    await tester.pump();
    expect(find.text('No radio contacts'), findsOneWidget);
    await tester.tap(find.text('Refresh radio contacts'));
    await tester.pump();
    expect(calls, ['refreshContacts']);
    sink.success({'connected': true, 'loading': true});
    await tester.pump();
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    sink.success({
      'connected': false,
      'error': 'Device disconnected',
      'contacts': [
        {'id': 'ab12', 'name': 'Test companion'},
      ],
    });
    await tester.pump();
    await tester.pump();
    expect(find.text('Last completed refresh'), findsOneWidget);
    expect(find.text('Device disconnected'), findsOneWidget);
    expect(find.text('Test companion'), findsOneWidget);
    expect(find.text('ab12'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:notoryx_darklink/data/companion_session.dart';

void main() {
  test('simulator connects and disconnects without hardware', () async {
    final connection = SimulatedCompanionConnection();
    expect(connection.link, CompanionLink.simulator);
    expect(connection.state, CompanionState.disconnected);
    await connection.connect();
    expect(connection.state, CompanionState.ready);
    await connection.connect();
    expect(connection.state, CompanionState.ready);
    await connection.disconnect();
    expect(connection.state, CompanionState.disconnected);
  });

  test('failed connection never becomes ready', () async {
    final connection = SimulatedCompanionConnection(failConnection: true);
    await connection.connect();
    expect(connection.state, CompanionState.failed);
    await connection.disconnect();
    expect(connection.state, CompanionState.disconnected);
  });
}

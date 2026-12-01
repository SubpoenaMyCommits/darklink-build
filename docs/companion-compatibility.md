# Companion compatibility baseline

The connection interface distinguishes Bluetooth, USB and simulator links. Only the local simulator is implemented. Its ready state signifies simulation readiness, not a verified radio handshake. The production message transport remains offline.

Upstream protocol reference: https://github.com/meshcore-dev/MeshCore/blob/main/docs/companion_protocol.md

## Hardware verification checklist

- Record device model, firmware revision, host OS and connection type.
- Pair or attach a consented companion device.
- Verify device identification, supported protocol capabilities and disconnect behavior against the pinned upstream documentation.
- Verify contact retrieval and normal message delivery on a controlled network.
- Do not report delivery based solely on local acceptance.
- Record unsupported commands, timeouts and recovery behavior.

No BLE or USB implementation, real device compatibility, or security guarantee is claimed by this increment.

## Prior baseline

PR #3 native Android and Intel macOS compilation, analysis, tests and artifact upload passed: https://github.com/TheLogsAreScreaming/NOTORYX-DARKLINK/actions/runs/46322405393. Hardware execution remains unverified.

## USB identification baseline

The desktop probe targets protocol 14 at MeshCore revision
[75b04ef](https://github.com/meshcore-dev/MeshCore/tree/75b04ef06def54b348400cb1b138afb6749ffd4f).
The wire framing follows `src/helpers/ArduinoSerialInterface.cpp` and the device
query and response layout follow `examples/companion_radio/MyMesh.cpp`.
The probe reads the board and firmware strings. It excludes the Bluetooth PIN
from the returned identity. Other protocol versions need their own verification.

## Intel macOS USB identification

Attach a MeshCore USB serial companion running firmware protocol 14. In the
desktop app, open **Companion** and select its callout port. Reopen the menu
to read the board and firmware, disconnect, or select a port again after
unplugging. Identification uses 115200 baud. Messaging remains local.
CI exercises the serial implementation with paired pseudo-terminals.
Record the board, firmware, macOS version and unplug/reconnect result from
a physical device before marking hardware compatibility verified.

# Companion compatibility baseline

The connection interface distinguishes Bluetooth, USB and simulator links. The simulator handles local connections. On Intel macOS, the Companion menu can also identify a USB serial device. Message delivery over radio and Bluetooth connectivity remain pending.

Upstream protocol reference: https://github.com/meshcore-dev/MeshCore/blob/main/docs/companion_protocol.md

## Hardware verification checklist

- Record device model, firmware revision, host OS and connection type.
- Pair or attach a consented companion device.
- Verify device identification, supported protocol capabilities and disconnect behavior against the pinned upstream documentation.
- Verify contact retrieval and normal message delivery on a controlled network.
- Do not report delivery based solely on local acceptance.
- Record unsupported commands, timeouts and recovery behavior.

## Prior baseline

PR #3 native Android and Intel macOS compilation, analysis, tests and artifact upload passed: https://github.com/TheLogsAreScreaming/NOTORYX-DARKLINK/actions/runs/46322405393. Hardware execution remains unverified.

## USB identification baseline

The desktop probe targets protocol 14 at MeshCore revision
[75b04ef](https://github.com/meshcore-dev/MeshCore/tree/75b04ef06def54b348400cb1b138afb6749ffd4f).
The wire framing follows `src/helpers/ArduinoSerialInterface.cpp` and the device
query and response layout follow `examples/companion_radio/MyMesh.cpp`.
The probe reads the board and firmware strings. It excludes the Bluetooth PIN
from the returned identity. Other protocol versions need their own verification.

### Hardware identification result — 2026-12-02

- Device: RAK 3401
- Firmware: v1.18.0-81dbae5
- Protocol: 14
- Host OS: macOS (Intel)
- Connection: USB serial at 115200 baud
- Contact transfer: 350 contacts enumerated, transfer complete
- Disconnect / reconnect: not yet recorded

## Intel macOS USB identification

Attach a MeshCore USB serial companion running firmware protocol 14. In the
desktop app, open **Companion** and select its callout port. Reopen the menu
to read the board and firmware, disconnect, or select a port again after
unplugging. Identification uses 115200 baud. Messaging remains local.
CI exercises the serial implementation with paired pseudo-terminals.
Record the board, firmware, macOS version and unplug/reconnect result from
a physical device before marking hardware compatibility verified.

### Reading USB contacts

On Intel macOS, identify a companion in the Companion menu, then open Contacts
and select **Refresh radio contacts**. The menu also offers a refresh action.
Names and full public keys appear after the radio finishes the list. A failed
transfer preserves the last complete result for that session. Selecting another
port clears it. Local contacts are managed separately. Hardware contact
enumeration still requires a physical-device test.

### Radio messaging over USB

After identification, the companion layer sends CMD_APP_START and waits for
RESP_CODE_SELF_INFO (5) before marking messaging ready. The Contacts screen
shows a chevron on each contact and taps open a per-contact thread once
messaging is ready. Outgoing messages display a pending clock icon, upgrade to
a single tick on RESP_CODE_SENT (6), and show double ticks on
PUSH_CODE_SEND_CONFIRMED (0x82). Incoming messages from RESP_CODE_CONTACT_MSG_RECV
(7) or V3 (16) show SNR when available. PUSH_CODE_MSG_WAITING (0x83) triggers
an immediate fetch cycle. All messaging requires a physical-device test before
marking hardware compatibility verified.

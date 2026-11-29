# Phase 1 — v0.1.0-alpha.1

## Architecture
UI/view model -> message repository -> transport interface. Offline transport never reports delivery.
Privacy preferences use SharedPreferencesAsync; no message content or key material is persisted. Messages are volatile. No telemetry or network access is implemented.

## Compatibility research
Primary reference: https://github.com/meshcore-dev/MeshCore/blob/main/docs/companion_protocol.md
Upstream wiki: https://github.com/meshcore-dev/MeshCore/wiki/Companion-Radio-Protocol
MeshCore companion firmware exposes a binary interface over BLE and USB; adapters must account for transport framing and firmware capabilities. Before implementing real connectivity, pin an upstream revision and verify device handshake, contact enumeration, sending, acknowledgments, disconnect handling and firmware matrix with consented hardware. No compatibility or encryption claim is made yet.

## Release gates
- Generate and commit platform runners using pinned Flutter SDK.
- Resolve and commit application dependency lockfile.
- Verify format, analysis, unit and widget tests.
- Add hardware-backed adapter and compatibility tests.
- Review secure storage and threat model before persisting communications.
- Produce verified build before touching separate release repository.

## Verification
Local Flutter/Dart unavailable; local tests not run. CI configured, results pending. No hardware tested. Current implementation is a local-only prototype, not a secure messenger.

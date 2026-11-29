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
Local Flutter/Dart unavailable; local tests not run. PR #1 head d67a510 passed formatting, static analysis and tests on Flutter 3.35.7: https://github.com/TheLogsAreScreaming/NOTORYX-DARKLINK/actions/runs/46321542258. No hardware tested. Current implementation is a local-only prototype, not a secure messenger.

## Build verification increment
The internal build workflow generates a web runner only if missing, builds an offline demonstration, and uploads the build and resolved dependency lockfile to the development repository Actions run. This is not a release or a native radio-capable build. Review generated files and commit platform runners and lockfile separately before reproducibility is claimed.

## Native build increment
PR #2 passed web compilation and artifact upload: https://github.com/TheLogsAreScreaming/NOTORYX-DARKLINK/actions/runs/46321953701.
Android and Intel macOS debug jobs generate missing runners in CI, ensure tracked application source remains unchanged, resolve dependencies, format-check, analyze, test and compile. Artifacts remain internal to development; they are not signed distribution releases. Native device execution, Bluetooth/USB hardware, iOS, Windows and Linux remain unverified. Generated runners and dependency lockfiles still require review and commitment.

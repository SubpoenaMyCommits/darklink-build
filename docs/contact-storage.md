# Contact storage foundation

Contact metadata has stable local IDs and display names. The repository validates uniqueness and stores one versioned JSON document through an injected private-store interface. The platform adapter delegates to flutter_secure_storage; errors propagate without plaintext fallback. No private keys or message bodies are stored by this increment. IDs do not establish cryptographic identity.

The adapter is not wired into the application UI yet. Device-level validation and native provisioning are mandatory before enabling it: verify macOS Keychain entitlements, Android backup exclusion and storage behavior, platform availability, recovery and deletion. Web storage is not approved for sensitive records. Unit tests use an in-memory fake and do not establish native secure-storage guarantees.

PR #4 passed all CI workflows, including native builds: https://github.com/TheLogsAreScreaming/NOTORYX-DARKLINK/actions/runs/46324932782.

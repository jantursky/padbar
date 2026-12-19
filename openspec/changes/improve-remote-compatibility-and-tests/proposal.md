# Proposal

## Why

Padbar ships 1.0.1 with 39 PadbarKit tests, but the 90% coverage gate leaves out `Discovery.swift` and all of `IdentityStore.swift` by ignore rule, and the app target (`Sources/Padbar`, about 2,000 lines) has no tests at all. Users also ask for things the library and the TV protocol already allow but Padbar does not do: waking a TV that is off, and text entry on TVs other than the SHIELD (androidtvremote2 issues #32 and #51, both still open). Library consumers (louis49/androidtv-remote #43) need to keep pairing data outside the sandbox, and today the public API has no documented way to do it.

## What Changes

- Make `Discovery` testable through a seam and bring the testable parts of `IdentityStore` into the coverage gate. `KeychainIdentityStore` stays excluded because it needs the real Keychain.
- Add `AppModel` tests with mock dependencies for the app's connection and key logic.
- Add Wake-on-LAN: a saved TV that is off is woken with a magic packet to its MAC address. The MAC is stored with the device. Devices without a MAC report that Wake is unavailable instead of failing silently.
- Fix text entry on TVs other than the SHIELD: replacing text in the focused field, and tracking the IME counters the TV sends. The change keeps the current `sendText` call unchanged.
- Complete the `RemoteKey` enum with the key codes in the Remote v2 protocol definition that PadbarKit does not yet name. Unknown codes keep working through the raw value.
- Add a typed `RemoteEvent.error(PadbarError)` for consumers. Failures already reach consumers as `ConnectionStatus.failed`, so the new event is additive and the status stays.
- Document and add export and import of `Pairing` (client identity and server fingerprint) for SPM users. The export contains a private key and the docs must say so.

Nothing removed or renamed. Every change is additive, so the release is a minor version: **1.1.0**. This is an umbrella change: all four batches archive and release together.

## Capabilities

### New Capabilities
- `coverage-gate`: how PadbarKit line coverage is measured, which files are ignored, and the 90% threshold that CI enforces.
- `device-wake`: waking a saved TV that is off with Wake-on-LAN, and the MAC address it needs.
- `text-entry`: typing text into the focused field on a TV, including the IME counters the TV tracks.
- `library-api`: the public key set, the typed error event, and the documented pairing export and import for package consumers.

### Modified Capabilities
- None. `openspec/specs/` is empty, so every requirement is new.

## Impact

- `Sources/PadbarKit/Discovery/Discovery.swift`, `Sources/PadbarKit/Security/IdentityStore.swift`: seams and tests.
- `Sources/PadbarKit/Devices/DeviceStore.swift`: optional `mac` field in `Device`. Older `devices.json` files still decode.
- `Sources/PadbarKit/Remote/RemoteClient.swift`, `RemoteProtocolHandler.swift`, `RemoteState.swift`, `RemoteKey.swift`: text entry, error event, extended key set.
- `Sources/PadbarKit/Security/ClientIdentity.swift`, `IdentityStore.swift`: pairing export and import.
- `Sources/Padbar/AppModel.swift`: Wake action and tests.
- `scripts/coverage.sh`: ignore regex. `Tests/PadbarKitTests/`: new tests.
- `apps/docs/docs/padbarkit.mdx`, `README.md`, `CHANGELOG.md`: docs and the 1.1.0 entry.
- Network: Wake-on-LAN sends a UDP broadcast, which the sandboxed app must be allowed to do. No new dependency is added.
- Not covered: cross-subnet wake, Wi-Fi-only standby, and voice input (deferred, separate change).

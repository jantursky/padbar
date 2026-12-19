# Tasks

## 1. Test seams and coverage gate

- [x] 1.1 Split `Sources/PadbarKit/Discovery/Discovery.swift`: move the `NWBrowser` glue to `Sources/PadbarKit/Discovery/BonjourBrowser.swift` and keep the result mapping in `Discovery.swift`; verify `swift build` succeeds and existing discovery behaviour is unchanged on a real Mac.
- [x] 1.2 Add unit tests for the result mapping (sorting, names, empty list) in `Tests/PadbarKitTests/UnitTests.swift`; verify `swift test` passes.
- [x] 1.3 Move `KeychainIdentityStore` to `Sources/PadbarKit/Security/KeychainIdentityStore.swift`; verify the file compiles and `MemoryIdentityStore` tests still pass.
- [x] 1.4 Change the ignore regex in `scripts/coverage.sh` to exclude `BonjourBrowser.swift` and `KeychainIdentityStore.swift` instead of `Discovery.swift` and `IdentityStore.swift`; verify `sh scripts/coverage.sh` prints a PadbarKit line coverage figure of at least 90%.
- [ ] 1.5 Add protocols `DiscoveryProviding` and `RemoteProviding` at the app edge and make `AppModel` depend on them; verify `sh scripts/build-app.sh` builds and the app behaves as before on a TV (manual check: discover, connect, press Home).
- [x] 1.6 Add a `PadbarAppTests` test target for the `Padbar` executable in `Package.swift` and `AppModel` tests with fakes for device upsert, reconnect after wake and connection status mapping in `Tests/PadbarAppTests/AppModelTests.swift`; verify `swift test` runs them without a TV on the network.
- [x] 1.7 Document the coverage split in `CONTRIBUTING.md`: which files are counted and why; verify the text matches `scripts/coverage.sh`.

## 2. Wake-on-LAN

- [x] 2.1 Add `mac: String?` to `Device` in `Sources/PadbarKit/Devices/DeviceStore.swift` with a default of `nil` in the initialiser; verify `UnitTests` decodes a 1.0.x `devices.json` fixture with `mac == nil`.
- [x] 2.2 Normalise MAC input (colons, dashes or none, case-insensitive) to 12 lowercase hex digits in a helper in `DeviceStore.swift`; verify unit tests cover valid, invalid and mixed-format input.
- [x] 2.3 Implement the magic packet in `Sources/PadbarKit/Wake/WakeOnLAN.swift` (six `0xFF` bytes, then the MAC sixteen times) and send it as a UDP broadcast to `255.255.255.255:9`; verify a unit test checks the packet bytes for a known MAC.
- [ ] 2.4 Add a `padbarctl wake <device>` command in `Sources/padbarctl/Padbarctl.swift` that uses the same sender; verify `swift run padbarctl wake SHIELD` on a Mac on the same network wakes a sleeping TV.
- [ ] 2.5 Add a MAC field next to the TV name in `Sources/Padbar/SettingsView.swift` with a hint on where to find it on the TV; verify the value is saved and reloaded after relaunch.
- [x] 2.6 Show Wake on LAN only for offline devices with a MAC in `Sources/Padbar/RemoteView.swift`, keep power-key Wake for sleeping TVs, and say why Wake on LAN is unavailable otherwise; verify no button is shown without a MAC and no packet is sent without one (`wakeWithoutAMACSendsNothing` and `wakeSendsTheSavedMAC` in `Tests/PadbarAppTests/AppModelTests.swift`).
- [x] 2.7 Document Wake and its local-network limit in `apps/docs/docs/getting-started.mdx` and `apps/docs/docs/troubleshooting.mdx`; verify `apps/docs` builds with its own build command.

## 3. Text entry on other TVs

- [x] 3.1 Change the counter handling in `Sources/PadbarKit/Remote/RemoteProtocolHandler.swift` to take every new `ImeKeyInject` and `ImeBatchEdit` value instead of only zero values; verify new unit tests fail on the old code and pass on the new code.
- [x] 3.2 Add a `TextEditMode` (`insert`, `replace`) parameter to `sendText` in `Sources/PadbarKit/Remote/RemoteClient.swift` with `insert` as the default, and build replace with `insert = 0` over the field's current value; verify tests cover both modes and the fallback to insert when the TV reports no value.
- [x] 3.3 Skip empty text in both modes; verify a unit test sends no message for `""`.
- [ ] 3.4 Run text entry on the NVIDIA SHIELD and the Samsung Q80 (insert and replace, two fields in a row); record the result in `apps/docs/docs/supported-devices.mdx`; verify both rows are filled in.
- [x] 3.5 Mark every model without hardware testing as untested in `apps/docs/docs/supported-devices.mdx` and in `README.md`; verify the table lists the untested state.

## 4. Library API and events

- [x] 4.1 Add the Android `KeyEvent` codes for channel up and down, info, guide, captions and TV input to `Sources/PadbarKit/Remote/RemoteKey.swift`, each checked against the Android `KeyEvent` source; verify a test maps each new name to its code and back.
- [x] 4.2 Add a `RemoteEvent.error(PadbarError)` case in `Sources/PadbarKit/Remote/RemoteState.swift` and emit it from `setStatus` when the status becomes `.failed`; verify a test on the connection-refused path receives both an `error` and a `status` event.
- [x] 4.3 Add `PairingExport` (versioned, base64 fields) and `Pairing.exported()` / `Pairing(importing:)` in `Sources/PadbarKit/Security/IdentityStore.swift`; verify a round-trip test reconnects a `MockTV` without pairing again.
- [x] 4.4 Reject an invalid import (bad base64, wrong version, bad key) with a thrown error and store nothing; verify a unit test for each case.
- [x] 4.5 Document the new keys, the `error` event (including that consumers should handle `@unknown default`), and pairing export with its private-key warning in `apps/docs/docs/padbarkit.mdx`; verify the docs build.
- [x] 4.6 Add the 1.1.0 entry under `## [Unreleased]` in `CHANGELOG.md` listing Added and the enum-case note; verify the entry matches the changes in groups 1 to 4.

## 5. Integration check

- [x] 5.1 Run `swift format lint -r Sources Tests --strict`, `sh scripts/coverage.sh` and `sh scripts/build-app.sh`; verify all three pass with the 90% gate.
- [x] 5.2 Run `openspec validate improve-remote-compatibility-and-tests --strict`; verify it passes.

## Workflow follow-up

- Release 1.1.0 from a tag after CI passes on `main`, with the notarized build from `release.yml`.
- Archive this change before applying any later change. All four batches archive together.

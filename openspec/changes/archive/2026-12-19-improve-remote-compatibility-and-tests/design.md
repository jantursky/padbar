# Design

## Context

PadbarKit (`Sources/PadbarKit`) is the library, `Sources/Padbar` the menu bar app, `Sources/padbarctl` the CLI. The app runs sandboxed with `com.apple.security.network.client` (`Support/Padbar.entitlements`), so outgoing UDP broadcast needs no new entitlement. Current seams: `IdentityStore` is a protocol with `MemoryIdentityStore` for tests; `Discovery` calls `NWBrowser` directly, so it cannot be tested. `RemoteClient` is an actor that runs its own reconnect loop. `Device` (`DeviceStore.swift`) holds id, name, host. The Remote v2 protobuf (`Protos/remote.proto`) has no MAC field, and key codes are Android `KeyEvent` values that the repo does not define. See proposal.md for why.

## Goals / Non-Goals

**Goals:**
- Count everything that can be tested without real services in the coverage gate, keep the gate at 90%.
- Keep every change additive so 1.1.0 is a minor release for app and library users.

**Non-Goals:**
- Wake across subnets, or learning the MAC from the network (see Decisions).
- Voice input, media key forwarding, pointer control (separate changes).
- Hardware verification on TVs that are not in the lab: they stay listed as untested.

## Decisions

**1. Coverage seams split along the system boundary.** `Discovery.swift` keeps the pure mapping from browse results to `[DiscoveredTV]` and gets tests with fabricated results. The `NWBrowser` glue moves to `Sources/PadbarKit/Discovery/BonjourBrowser.swift`, which is ignored with the other system glue. `KeychainIdentityStore` moves to `KeychainIdentityStore.swift`, so the ignore regex can name that one file instead of all of `IdentityStore.swift`.
- Alternative: keep one file and raise the ignore list. Rejected: it hides the mapping logic.

**2. AppModel tests use protocols at the app edge.** `AppModel` depends on a small `DiscoveryProviding` and `RemoteProviding` protocol; `RemoteClient` and `Discovery` conform in the app target. Tests use fakes. Only the logic that decides (Wake eligibility, device upsert, reconnect on wake) is tested this way.
- Alternative: test through the real actors with `MockTV`. Rejected for the app layer: it needs the network and is slow.

**3. MAC address is entered by the user.** `Device` gets `mac: String?`, normalized to 12 hex digits on save. Settings has a field next to the TV name, with a hint on where to find it on the TV.
- Rejected: Bonjour TXT (not in the `_androidtvremote2` records this code reads; unverified for others), reading the ARP table (the sandboxed app cannot run `arp`), a MAC field in the protocol (none exists).
- Later: the MAC could be learned from the LAN once a TV has answered, but that needs its own research.

**4. Wake is a UDP broadcast to 255.255.255.255:9.** The packet is six `0xFF` bytes plus the MAC repeated sixteen times. It is sent with `NWConnection` over UDP with broadcast allowed, in a new `WakeOnLAN.swift` in PadbarKit so `padbarctl` can use it too.

**5. Text counters are last-wins.** `RemoteProtocolHandler` currently sets `imeCounter` and `fieldCounter` only when they are zero, so counters that change later are ignored. The fix takes every new `ImeKeyInject` or `ImeBatchEdit` value. `text(_:)` keeps insert behaviour by default.
- Replace mode: an edit with `insert = 0` whose range covers the field's current value, read from the TV's `textFieldStatus`. If the TV reports no value, replace falls back to insert, and the documentation says so. This is the one behaviour that can only be checked on hardware.

**6. Key codes come from the Android `KeyEvent` table.** Add the codes for channel up and down, info, guide, captions and TV input. Each value is checked against the Android `KeyEvent` source before it is written, because the repo does not define them.

**7. `RemoteEvent.error` is emitted with the existing status change.** `setStatus` emits `.error` whenever the new status is `.failed`. `ConnectionStatus.failed` stays, so existing consumers keep working.
- Risk: adding a case to a public enum breaks any consumer that switches over `RemoteEvent` without `@unknown default`. See Risks.

**8. Pairing export is a versioned value.** `PairingExport` (Codable, `version: 1`) holds base64 DER certificate, base64 private key, and base64 server fingerprint. `Pairing.exported()` produces it and `Pairing(importing:)` validates it through `ClientIdentity(certificateDER:privateKeyData:)` before returning a value. Nothing is written to any store on import.

## Risks / Trade-offs

- [Enum case breaks exhaustive switches] → Changelog entry under Added, note in docs that consumers should handle `@unknown default`. This is the one change that a consumer can feel at compile time.
- [Replace mode may not match on every TV] → Documented fallback to insert and listed as untested on other models (spec: text-entry).
- [Wake fails across subnets or on Wi-Fi-only standby] → Spec says local network only. Docs say so.
- [Coverage can drop below 90% after moving files] → Tests for the mapping land in the same change; gate checked before archive.
- [Exported pairing contains a private key] → Warning in docs and in the API doc comment.
- [One umbrella change] → All four batches archive together. If one part is not ready, the whole change waits. That was your choice; a split is still possible before apply.

## Migration Plan

- `devices.json` written by 1.0.x decodes with `mac = nil`. No migration step.
- Release 1.1.0 from a tag after the CI gate passes. Rollback: release 1.1.1 with the previous behaviour; the new optional field is ignored by older builds.

## Open Questions

None that change the specs or the task breakdown. Replace-mode behaviour on each TV model is verified in tasks, and the outcome is written into the docs.

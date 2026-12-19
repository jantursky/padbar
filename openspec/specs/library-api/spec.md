# library-api Specification

## Purpose
Defines the public PadbarKit surface that package consumers rely on: the full set of remote keys, a typed error event for connection failures, and a documented way to export and import pairing data for apps outside the Padbar sandbox.

## Requirements

### Requirement: Remote keys cover the protocol key set
`RemoteKey` SHALL name the Android key codes that TV remotes use for channel, guide, info, captions and input, and unknown key codes SHALL still be sendable through a raw value.

#### Scenario: Newly named key is sent
- **WHEN** a consumer sends a key added in this version
- **THEN** the TV receives the key code that the protocol defines for it

#### Scenario: Unknown code still works
- **WHEN** a consumer sends a raw key code that has no name
- **THEN** the code is sent unchanged

### Requirement: Connection errors arrive as a typed event
`RemoteEvent` SHALL include an `error` case carrying a `PadbarError` whenever the connection fails, in addition to the existing status event.

#### Scenario: Connection fails
- **WHEN** the TV cannot be reached
- **THEN** consumers receive an `error` event with `unreachable` and a `status` event with `failed`

#### Scenario: Not paired
- **WHEN** the TV no longer recognises the Mac
- **THEN** consumers receive an `error` event with `notPaired`

### Requirement: Pairing can be exported and imported
PadbarKit SHALL export a pairing as a value that contains the client identity and the TV fingerprint, and SHALL import that value back to an equal pairing. The exported value contains a private key.

#### Scenario: Round trip
- **WHEN** a pairing is exported and the export is imported
- **THEN** the imported pairing reconnects to the same TV without pairing again

#### Scenario: Invalid export
- **WHEN** an import value is not a valid export
- **THEN** the import throws an error and no pairing is stored

### Requirement: Export warns about the private key
The documentation for pairing export SHALL state that the exported value contains a private key and must be stored like a password.

#### Scenario: Docs read before export
- **WHEN** the PadbarKit docs describe pairing export
- **THEN** the page includes a warning that the export contains a private key

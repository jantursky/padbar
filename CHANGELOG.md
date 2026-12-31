# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
this project uses [Semantic Versioning](https://semver.org).

## [Unreleased]

## [1.3.0] - 2026-12-31

### Added

- A **Type on the TV** setting. Turn it off if the TV switches its keyboard when
  Padbar connects; typing and the current app name are then not available.
  `RemoteClient` takes `textInput` for the same.

## [1.2.0] - 2026-12-20

### Added

- Volume, mute, play, home, back and power actions in Shortcuts and Vocal
  Shortcuts, and a Voice tab in Settings that explains how to set them up.
- `padbar://key/<name>` URLs press any TV button.

## [1.1.0] - 2026-12-19

### Added
- Wake-on-LAN: save a TV's MAC address in Settings, then wake a TV that is off. `padbarctl wake` and `WakeOnLAN.send(mac:)` send the magic packet on the local network.
- Text entry follows the TV's input counters, so it works on more TVs. `sendText` takes a mode: insert at the cursor (the default) or replace the field.
- `RemoteKey` gains channel up and down, info, guide, captions, TV and TV input.
- `RemoteEvent.error` reports a connection failure as a typed event, next to the existing status.
- `Pairing.exported()` and `Pairing(importing:)` move a pairing to another app. The export contains a private key.

### Changed
- `RemoteEvent` has a new `error` case. Code that switches over it needs to handle the case or use `@unknown default`.
- The coverage gate counts the Bonjour result mapping. Only the Bonjour browser and the Keychain store are excluded from PadbarKit coverage. The app model has its own tests in `PadbarAppTests`, outside the gate.
- Text entry has not been run on hardware yet, so the supported devices table marks it untested.

## [1.0.1] - 2026-12-19

### Changed
- The popover shows the app name at the top.

### Fixed
- The popover no longer keeps empty space above and below a shorter screen, such as the one for a sleeping TV.

## [1.0.0] - 2026-12-18

### Added
- `PadbarKit`: discovery, pairing, remote session with reconnect, text input and app links.
- Volume and mute can go straight to a Samsung TV on the network (Settings, General).
- Menu bar app with remote, keyboard mode, app launcher and settings.
- Glass look for the remote, and a touch surface: swipe for arrows, click to select,
  two-finger click for back, hold for a long press.
- Holding a key long presses it, and the keyboard drives the TV while the popover is open.
- `padbarctl` command line client.

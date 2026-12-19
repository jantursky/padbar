# Changelog

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and
this project uses [Semantic Versioning](https://semver.org).

## [Unreleased]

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

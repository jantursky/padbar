<p align="center">
  <img src=".github/assets/banner.svg" alt="Padbar: macOS TV remote, open source" width="420">
</p>

# Padbar

A small macOS menu bar remote for Android TV and Google TV, with `PadbarKit`, the
Swift package behind it, and `padbarctl`, a command line client.

It speaks the same Android TV Remote protocol (v2) as the phone remote, over your
local network. No developer mode, ADB, account or cloud service.

## What it does

- Finds TVs with Bonjour, or takes an IP address. Pairs once with the code on screen.
- D-pad, Select, Back, Home, Menu, Apps, transport keys, power and volume.
- Touch surface: swipe for arrows, click to select, two-finger click for back, hold for a long press.
- Hold any key to long press it. While the popover is open the arrows, Return, Esc and Space drive the TV.
- Remote mode: press ⌃⌥R and drive the TV with the keyboard. Keys can be remapped.
- Can send volume and mute straight to a Samsung TV, for boxes that cannot change the volume themselves.
- Types text from the Mac into the focused field on the TV.
- Launches apps by link or package name from an editable grid.
- Shows whether the TV is online, asleep or offline, and reconnects after sleep.

Not there yet: media key forwarding, pointer (mouse) control, the ADB extras and the
SHIELD-only features.

## Download

Get the notarized app for Apple Silicon Macs from the
[latest release](https://github.com/jantursky/padbar/releases/latest), unzip it
and move Padbar to Applications. It needs macOS 13 or later.

## Build and run

Needs macOS 13 or later to run and Xcode 26 (Swift 6.2) or later to build.

```sh
sh scripts/build-app.sh
open build/Padbar.app
```

macOS asks for permission to use the local network the first time. Allow it, or
no TV will show up.

## Pairing

1. Turn the TV on and open Padbar from the menu bar.
2. Choose your TV under **Choose your TV**, or type its IP address.
3. The TV shows a six-character code. Type it into Padbar and press **Pair**.

The certificate made for this pairing is kept in your Keychain. You pair again
only if you forget the TV or it forgets the Mac.

## Command line

```sh
swift run padbarctl discover
swift run padbarctl pair SHIELD
swift run padbarctl key home down select
swift run padbarctl text "hello"
swift run padbarctl open org.xbmc.kodi
swift run padbarctl status
```

The app is sandboxed, so it and the command line tool keep separate pairings.

## Use the package

```swift
.package(url: "https://github.com/jantursky/padbar.git", from: "1.0.0")
```

```swift
import PadbarKit

let identity = try ClientIdentity.generate(commonName: "My app")
let session = try await PairingSession.start(host: host, identity: identity, clientName: "My app")
let pairing = try await session.finish(code: codeFromScreen)

let remote = RemoteClient(host: host, pairing: pairing)
try await remote.waitUntilConnected()
try await remote.send(.home)
try await remote.open(link: "https://www.youtube.com")

for await event in await remote.events() {
    print(event)
}
```

## How it works

1. `Discovery` browses for `_androidtvremote2._tcp`.
2. `PairingSession` runs the handshake on port 6467 and proves knowledge of the code.
3. `RemoteClient` keeps the session on port 6466 alive and pins the TV's key.

The details are in [docs/PROTOCOL.md](docs/PROTOCOL.md).

## Troubleshooting

| Problem | What to try |
| --- | --- |
| No TV is found | System Settings → Privacy & Security → Local Network → allow Padbar. Mac and TV must be on the same network. |
| Pairing never shows a code | Update **Android TV Remote Service** on the TV (version 5 or newer). |
| Pairing keeps failing | On the TV: Settings → Apps → Show system apps → Android TV Remote Service → Storage → Clear data. |
| macOS asks for Keychain access after a rebuild | Ad-hoc signatures change on every build. Choose **Always Allow**. |
| Volume shows no number | The TV reports none, common with HDMI-CEC. The buttons still send volume keys. |

## Supported devices

| Device | State |
| --- | --- |
| NVIDIA SHIELD Android TV | Discovery, pairing, power state and current app verified |
| Other Android TV and Google TV devices | Expected to work, not tested |

## Prior art

- [androidtvremote2](https://github.com/tronikos/androidtvremote2) (Python) and
  [androidtv-remote](https://github.com/louis49/androidtv-remote) (Node) implement
  the same protocol and made it understandable.
- [couchbar](https://github.com/ricardobranco/couchbar) is a Swift menu bar remote
  built mainly on wireless ADB, with screen mirroring. Use it if you want that.

## License

MIT. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Padbar is not affiliated with
or endorsed by Google or NVIDIA.

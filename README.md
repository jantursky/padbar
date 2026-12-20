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

## Voice commands

Padbar adds actions such as **Volume Up** and **Mute** to Shortcuts. Give one a
phrase under System Settings → Accessibility → Speech → Vocal Shortcuts.

Any other button has a URL, such as `padbar://key/menu`, with the same key names
as `padbarctl`.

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

| Device | State | Text entry |
| --- | --- | --- |
| NVIDIA SHIELD Android TV | Discovery, pairing, power state and current app verified | Untested: not yet run on hardware |
| Other Android TV and Google TV devices | Expected to work, not tested | Untested |

## Prior art

- [androidtvremote2](https://github.com/tronikos/androidtvremote2) (Python) and
  [androidtv-remote](https://github.com/louis49/androidtv-remote) (Node) implement
  the same protocol and made it understandable.
- [couchbar](https://github.com/ricardobranco/couchbar) is a Swift menu bar remote
  built mainly on wireless ADB, with screen mirroring. Use it if you want that.

<!-- PROJECTS:START -->
## Other Projects & Products

<table align="center">
  <tr>
    <td align="center" valign="top" width="33%">
      <a href="https://github.com/jantursky/" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/github-dark.svg">
          <img src="https://apptiary.com/projects/icons/github-light.svg" alt="GitHub Profile" width="48" height="48">
        </picture>
        <br><b>GitHub Profile</b>
      </a>
      <br><sub>Open-source repositories &amp; code</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://podcasttotranscript.com/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=podcast-to-transcript" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/podcasttotranscript-dark.svg">
          <img src="https://apptiary.com/projects/icons/podcasttotranscript-light.svg" alt="Podcast To Transcript" width="48" height="48">
        </picture>
        <br><b>Podcast To Transcript</b>
      </a>
      <br><sub>Podcast transcripts, summaries &amp; chapters</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://loupekit.com/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=loupekit" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/loupekit-light.svg">
          <img src="https://apptiary.com/projects/icons/loupekit-light.svg" alt="LoupeKit" width="48" height="48">
        </picture>
        <br><b>LoupeKit</b>
      </a>
      <br><sub>Tech stack, design tokens, AI code checker</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%">
      <a href="https://textarray.com/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=textarray" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/textarray-light.svg">
          <img src="https://apptiary.com/projects/icons/textarray-light.svg" alt="TextArray" width="48" height="48">
        </picture>
        <br><b>TextArray</b>
      </a>
      <br><sub>Online text transformation tool</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://addonhive.com/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=addonhive" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/addonhive-dark-v3.svg">
          <img src="https://apptiary.com/projects/icons/addonhive-light-v3.svg" alt="AddonHive" width="48" height="48">
        </picture>
        <br><b>AddonHive</b>
      </a>
      <br><sub>Addons &amp; integrations hub</sub>
    </td>
    <td align="center" valign="top" width="33%">
      <a href="https://apptiary.com/mobile/games/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=mobile-games-and-apps" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/stores-dark-v2.svg">
          <img src="https://apptiary.com/projects/icons/stores-light-v2.svg" alt="Mobile Games &amp; Apps" width="48" height="48">
        </picture>
        <br><b>Mobile Games &amp; Apps</b>
      </a>
      <br><sub>Android &amp; iOS Applications</sub>
    </td>
  </tr>
  <tr>
    <td align="center" valign="top" width="33%">
      <a href="https://jantursky.com/?utm_source=padbar&amp;utm_medium=readme&amp;utm_campaign=other-projects&amp;utm_content=and-more" target="_blank" rel="noopener noreferrer">
        <picture>
          <source media="(prefers-color-scheme: dark)" srcset="https://apptiary.com/projects/icons/more-dark.svg">
          <img src="https://apptiary.com/projects/icons/more-light.svg" alt="And more" width="48" height="48">
        </picture>
        <br><b>And more</b>
      </a>
      <br><sub>More projects, writing &amp; contact</sub>
    </td>
  </tr>
</table>
<!-- PROJECTS:END -->

## License

MIT. See [LICENSE](LICENSE) and [NOTICE](NOTICE). Padbar is not affiliated with
or endorsed by Google or NVIDIA.

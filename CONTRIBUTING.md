# Contributing

Bug reports and small, focused pull requests are welcome.

```sh
sh scripts/coverage.sh          # tests and the coverage gate
swift format lint -r Sources Tests --strict
sh scripts/build-app.sh         # the app bundle
```

- Code under `Sources/PadbarKit/Proto` is generated. Edit `Protos/` and run `sh scripts/protos.sh`.
- Tests talk to a TLS mock TV on loopback, so no hardware is needed.
- The coverage gate counts every PadbarKit file except generated protobuf code, `BonjourBrowser.swift` (Bonjour and Network.framework calls) and `KeychainIdentityStore.swift` (the real Keychain). The app and `padbarctl` are not counted. `Tests/PadbarAppTests` tests `AppModel` with fakes for discovery and the remote session.
- Say in the pull request which TV you tried, if any.

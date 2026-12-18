# Contributing

Bug reports and small, focused pull requests are welcome.

```sh
sh scripts/coverage.sh          # tests and the coverage gate
swift format lint -r Sources Tests --strict
sh scripts/build-app.sh         # the app bundle
```

- Code under `Sources/PadbarKit/Proto` is generated. Edit `Protos/` and run `sh scripts/protos.sh`.
- Tests talk to a TLS mock TV on loopback, so no hardware is needed.
- Say in the pull request which TV you tried, if any.

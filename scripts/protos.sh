#!/bin/sh
# Regenerates Sources/PadbarKit/Proto from Protos/. Needs protoc; builds the
# Swift plugin from the resolved swift-protobuf checkout.
set -eu
cd "$(dirname "$0")/.."
swift package resolve
swift build --package-path .build/checkouts/swift-protobuf --product protoc-gen-swift -c release
plugin="$(swift build --package-path .build/checkouts/swift-protobuf -c release --show-bin-path)/protoc-gen-swift"
protoc --plugin="protoc-gen-swift=$plugin" --proto_path=Protos \
  --swift_out=Sources/PadbarKit/Proto Protos/pairing.proto Protos/remote.proto

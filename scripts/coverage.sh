#!/bin/sh
# Runs the tests and fails when PadbarKit line coverage drops below the gate.
# Bonjour and Keychain code needs real system services, so it is not counted.
set -eu
cd "$(dirname "$0")/.."
swift test --enable-code-coverage
json="$(swift test --show-codecov-path)"
mkdir -p coverage
profile="$(dirname "$json")/default.profdata"
binary="$(find -L "$(swift build --show-bin-path)" -path '*Tests.xctest/Contents/MacOS/*' -type f -perm -111 | head -1)"
ignore='\.pb\.swift|/\.build/|/Tests/|BonjourBrowser\.swift|KeychainIdentityStore\.swift|/Sources/Padbar/|/Sources/padbarctl/'
xcrun llvm-cov export -format=lcov "$binary" -instr-profile "$profile" -ignore-filename-regex="$ignore" > coverage/lcov.info
awk -F: -v gate="${COVERAGE_GATE:-90}" '
  /^LF:/ { total += $2 } /^LH:/ { hit += $2 }
  END { pct = 100 * hit / total; printf "PadbarKit line coverage: %.1f%% (gate %d%%)\n", pct, gate; exit pct < gate }
' coverage/lcov.info

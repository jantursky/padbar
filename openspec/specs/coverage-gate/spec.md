# coverage-gate Specification

## Purpose
Defines how PadbarKit test coverage is measured and enforced, so that the networking and protocol code that can be tested without real system services stays covered as the code changes.

## Requirements

### Requirement: Coverage counts testable PadbarKit code
The coverage script SHALL count line coverage for every PadbarKit source file except generated protobuf code and system glue that needs real services: the Keychain identity store and the Bonjour browser.

#### Scenario: Discovery is counted
- **WHEN** `scripts/coverage.sh` runs
- **THEN** `Sources/PadbarKit/Discovery/Discovery.swift` is included in the LCOV report and the Bonjour browser file is excluded

#### Scenario: Keychain store stays excluded
- **WHEN** `scripts/coverage.sh` runs
- **THEN** `KeychainIdentityStore` is excluded from the LCOV report and the in-memory store is included

### Requirement: Coverage gate fails below threshold
The coverage script SHALL exit non-zero when PadbarKit line coverage is below the gate, which defaults to 90 percent and can be set with `COVERAGE_GATE`.

#### Scenario: Coverage below gate
- **WHEN** line coverage is 89.9 percent and the gate is 90
- **THEN** the script prints the percentage and the gate and exits non-zero

### Requirement: App target has tests for its model
The `Padbar` app target SHALL have unit tests for `AppModel` that run with mock dependencies and do not touch the network, Keychain or Bonjour.

#### Scenario: Model tests run without a TV
- **WHEN** `swift test` runs
- **THEN** the `AppModel` tests complete without a TV on the network

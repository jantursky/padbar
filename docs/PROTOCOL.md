# Android TV Remote protocol v2

What Padbar speaks to the "Android TV Remote Service" on a TV. The protocol is
not published by Google; this describes the behaviour Padbar relies on, learned
from the projects listed in `NOTICE`.

## Transport

| Port | Purpose |
| --- | --- |
| 6467 | pairing |
| 6466 | remote session |

The TV announces itself over Bonjour as `_androidtvremote2._tcp` (port 6466).

Both ports use TLS with a client certificate. The client uses a self-signed
2048-bit RSA certificate. The TV's certificate is self-signed too, so Padbar
remembers a fingerprint of its public key during pairing and refuses a different
one later.

Every message is one protobuf message preceded by its length as a varint.

## Pairing

Messages are `OuterMessage` (`Protos/pairing.proto`), always with
`protocol_version = 2` and `status = STATUS_OK`.

| Step | Client sends | TV answers |
| --- | --- | --- |
| 1 | `pairing_request` with `service_name = "atvremote"` | `pairing_request_ack` |
| 2 | `options`: hexadecimal, 6 symbols, role input | `options` |
| 3 | `configuration` with the same encoding | `configuration_ack`, and the code appears on screen |
| 4 | `secret` | `secret_ack` |

### The secret

The code is six hex digits. The first byte is a check byte, the other two are a
nonce.

    secret = SHA-256(client modulus ‖ client exponent ‖ server modulus ‖ server exponent ‖ nonce)

Modulus and exponent are big-endian without leading zero bytes. `secret[0]` must
equal the check byte, so a typing mistake is detected before anything is sent.
A wrong secret is answered with `STATUS_BAD_SECRET`.

## Remote session

Messages are `RemoteMessage` (`Protos/remote.proto`).

1. The TV sends `configure` with a bit set of features it supports. The client
   answers with `configure`, listing the features it wants from that set.
2. The TV sends `set_active`; the client answers with its features.
3. The TV sends `start`. `started` says whether it is awake. Commands may be sent
   from now on.

| Feature | Bit |
| --- | --- |
| ping | 0 |
| key injection | 1 |
| IME (text) | 2 |
| power | 5 |
| volume | 6 |
| app links | 9 |

The TV sends `ping_request` every few seconds and expects `ping_response` with the
same `val1`. Padbar treats 16 seconds of silence as a dead connection.

### Commands

- **Keys**: `key_inject` with an Android key code and a direction: `SHORT` for a
  tap, or `START_LONG` followed by `END_LONG` for a held key.
- **Text**: `ime_batch_edit` carrying the counters last reported by the TV in
  `ime_key_inject` or `ime_show_request`, and one edit with the text and the
  cursor position after it (in UTF-16 units).
- **Apps**: `app_link_launch_request` with a URL. A package can be opened with
  `market://launch?id=<package>`.

### Notifications

- `set_volume_level`: level, maximum and mute. Some setups report a maximum of 0,
  for example when volume is handled over HDMI-CEC.
- `ime_key_inject`: the app in the foreground.
- `start`: the TV went to sleep or woke up.

## Verified on

NVIDIA SHIELD Android TV: discovery, pairing, the session handshake, power state
and current app. Both ports present the same certificate.

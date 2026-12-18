# Security

Report a vulnerability through GitHub's private reporting on this repository
(Security → Report a vulnerability). Please do not open a public issue.

## Things to know

- TVs use self-signed certificates. Padbar trusts the key it saw during pairing
  and refuses another one. Pairing itself is protected by the on-screen code.
- The client private key is stored in the login Keychain.
- Text you send to the TV, passwords included, travels over TLS on your network.
- There is no telemetry and nothing leaves the local network.

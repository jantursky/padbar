# device-wake Specification

## Purpose
Lets a saved TV that is off be woken from the Mac with a Wake-on-LAN magic packet, when the TV's MAC address is known, so the user does not need the physical remote to turn it on.

## Requirements

### Requirement: Saved TVs can store a MAC address
A saved device SHALL have an optional MAC address. Devices saved before this change SHALL load without a MAC address and keep working.

#### Scenario: Old device list still loads
- **WHEN** the app loads a `devices.json` written by version 1.0.x
- **THEN** every device loads with no MAC address and the list is unchanged

#### Scenario: MAC address is saved with the device
- **WHEN** a MAC address is set for a device
- **THEN** it is saved with that device and loaded again on the next launch

### Requirement: Wake on LAN sends a magic packet to a known MAC address
When the selected TV is off or offline and has a MAC address, the app SHALL send a Wake-on-LAN magic packet to that MAC address on the local network when the user chooses Wake on LAN.

#### Scenario: Waking an off TV
- **WHEN** the user chooses Wake on LAN for a device that is offline and has a MAC address
- **THEN** the app sends a magic packet for that MAC address by UDP broadcast on the local network

#### Scenario: Wake on LAN is not offered for a TV that is on
- **WHEN** the selected device is online
- **THEN** no Wake on LAN button is shown and no packet is sent

### Requirement: Wake on LAN needs a MAC address
The app SHALL show Wake on LAN only for devices with a MAC address. For other devices it SHALL say why Wake on LAN is unavailable and SHALL NOT send any packet.

#### Scenario: No MAC address saved
- **WHEN** an offline device has no MAC address
- **THEN** the offline view says a MAC address is needed in Settings and offers no Wake on LAN button

#### Scenario: Wake invoked without a MAC address
- **WHEN** Wake on LAN is requested for a device with no MAC address
- **THEN** no packet is sent and the app reports that a MAC address is needed

### Requirement: Power-key Wake for a sleeping TV is unchanged
A TV that is connected but asleep SHALL keep the Wake action that sends the power key. Wake on LAN is not used for it.

#### Scenario: Sleeping TV keeps power-key Wake
- **WHEN** the connected TV reports it is asleep
- **THEN** the Wake action sends the power key and no magic packet is sent

### Requirement: Wake on LAN stays on the local network
Wake-on-LAN packets are broadcast on the local network only. The app SHALL NOT claim a TV on another subnet will wake.

#### Scenario: TV on another subnet
- **WHEN** the user wakes a TV that is on a different subnet
- **THEN** no error is raised and the app reports that the packet was sent on the local network only

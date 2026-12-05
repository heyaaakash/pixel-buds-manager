# Maestro protocol notes

The client uses macOS IOBluetooth to open a Bluetooth Classic RFCOMM channel to a paired device. It checks for either of the service UUIDs below.

| Family | RFCOMM service UUID used by the client |
| --- | --- |
| Pixel Buds Pro and Pro 2 | `25e97ff7-24ce-4c4c-8951-f764a708f7b5` |
| Pixel Buds A-Series | `3a046f6d-24d2-7655-6534-0d7ecb759709` |

On the wire, RFCOMM carries HDLC frames. Each frame contains a varint address, a control byte, the Pigweed RPC packet, and a CRC-32. The RPC packet and its Maestro payload use Protocol Buffers. Service and method IDs use Pigweed’s 65599 hash.

The client probes six RPC channels with `GetSoftwareInfo` and uses the first successful channel. It then listens to `SubscribeRuntimeInfo` for battery and case placement and `SubscribeToSettingsChanges` for setting updates. Setting writes use `WriteSetting`.

Start in [MaestroClient.swift](../Sources/Core/MaestroClient.swift) for discovery, handshake, subscriptions, and settings. [MaestroModels.swift](../Sources/Protocol/MaestroModels.swift) contains the app’s mapping of service, method, and setting IDs. Pigweed documents the underlying [HDLC framing](https://pigweed.dev/pw_hdlc/) and [RPC wire format](https://pigweed.dev/pw_rpc/wire_protocol.html).

The bundled `--test` flag runs codec and model checks without Bluetooth. The `--diag` flag connects to paired earbuds, prints connection activity, and attempts to read the current noise mode.

---
name: ble-protocol-decoder
description: >-
  Discovers, captures, decodes, and verifies Bluetooth Low Energy (BLE) TX/RX
  protocols for any owned BLE peripheral (RGB LED strips, smart bulbs, scales,
  thermometers, desks, keyboards, sensors, wearables) without decrypting or
  disassembling vendor binaries. Use when the user wants to scan BLE devices,
  map GATT services/characteristics and ATT MTU, sniff or log BLE packets,
  diff raw hex frames to reverse-engineer fields/checksums, replay commands
  standalone, or fix real-time BLE streaming lag with closed-loop ACK pacing
  (BLE V-Sync). Do not use for binary DRM decryption, Classic Bluetooth RFCOMM,
  or Wi-Fi-only protocols.
---

# BLE Protocol Decoder (`ble-protocol-decoder`)

## Overview

End-to-end engineering runbook and CLI toolkit for reverse-engineering any
Bluetooth Low Energy (BLE) peripheral's `TX`/`RX` wire protocol via live
observation and building clean, standalone controllers (macOS/iOS CoreBluetooth
or cross-platform Python `bleak`).

## Safety & Scope Rules

- Operate strictly on physical BLE hardware owned by the user.
- Use only standard OS Bluetooth APIs, runtime app logs (`stderr`), official
  OS tracers (macOS PacketLogger, Android Bluetooth HCI snoop), or passive RF
  sniffers.
- Never decrypt, patch, attach debuggers to, or disassemble DRM-protected
  vendor binaries, and never commit vendor app binaries into repositories.

## Quick Start

```bash
# 1. Scan nearby BLE peripherals (macOS CoreBluetooth)
swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift \
  --scan --seconds 6 --output /tmp/ble_scan.json

# 2. Inspect target GATT services, characteristics, and settled ATT MTU
swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift \
  --inspect <PERIPHERAL_UUID> --seconds 6 --output /tmp/ble_gatt.json

# 3. Diff captured hex frames to detect headers, seq counters, lengths, and checksums
python3 .agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py \
  --frame "off=00 01 80 00 00 0e 0f 0b e0 01 00 24 00 00 00 00 00 00 00 00 00 00" \
  --frame "on=00 02 80 00 00 0e 0f 0b e0 01 00 23 00 00 00 00 00 00 00 00 00 00" \
  --output /tmp/ble_diff.json
```

## Utility Scripts

All helper scripts write structured JSON to `--output` and keep stdout concise.

### 1. `scripts/ble_scan.swift` (macOS CoreBluetooth Scanner & GATT Inspector)
- `--scan --seconds <N> --output <path.json>`: Scans nearby BLE peripherals and
  records `id`, `name`, `rssi`, `isConnectable`, `serviceUUIDs`,
  `manufacturerDataHex`, and `serviceDataHex` sorted by RSSI.
- `--inspect <UUID> --seconds <N> --output <path.json>`: Connects to the target
  peripheral, enumerates every GATT service and characteristic (with
  `read`/`write`/`writeWithoutResponse`/`notify`/`indicate` flags), subscribes
  to notify/indicate characteristics, waits `0.5 s` for ATT MTU negotiation,
  and logs both `initialMTU` and `settledMTU` plus any initial notifications.

### 2. `scripts/ble_hex_diff.py` (Differential Hex Frame & Checksum Analyzer)
- `--frame "label=HEX..."` (repeatable) or `--input <file>` (one `label=hex`
  or raw hex line per frame), plus required `--output <path.json>`.
- Optional `--bitpack <byte_offset>` inspects big/little-endian `u16` and common
  bit-packed splits (such as 9+7 bit `(hue << 7) | sat`) at that offset.
- Classifies every byte offset as `constant`, `sequence_candidate` (`+1 mod 256`),
  or `variable`, detects length-field candidates, and tests common checksums
  (`sum8`, `twos_complement_sum8`, `xor8`, `crc16_modbus` LE/BE).

## 6-Phase Workflow

### Phase 1 — Prepare Peripheral & Discover Advertising Data
1. Confirm all vendor mobile/desktop apps are completely closed (most BLE
   peripherals enforce a **single-central lock** and stop advertising while
   connected).
2. Run [ble_scan.swift](./scripts/ble_scan.swift) with `--scan` (or `bleak` on
   Linux/Windows).
3. Inspect `name`, `manufacturerDataHex` (first 2 LE bytes = Bluetooth SIG
   Company ID), `serviceUUIDs`, and `serviceDataHex` (often encodes MAC,
   Product ID, firmware version, or live telemetry).

### Phase 2 — Map GATT & Negotiated ATT MTU
1. Run `ble_scan.swift --inspect <UUID> --output /tmp/ble_gatt.json`.
2. Record the `TX` characteristic (`write` / `writeWithoutResponse`), the `RX`
   characteristic (`notify` / `indicate`, CCCD `0x2902`), and `settledMTU`.
3. Never judge MTU immediately on `didConnect` — CoreBluetooth often reports
   `20 B` for the first ~300–450 ms before settling at `182 B`–`512 B`.

### Phase 3 — Capture Live TX/RX Traffic
Read [references/capture_methods.md](./references/capture_methods.md) and pick
the lightest working capture channel:
1. **macOS Runtime `stderr` Log**: `open -n -a "<VendorApp>.app" --stderr /tmp/ble_stderr.log`.
2. **macOS PacketLogger**: Official Apple kernel-level ATT/HCI trace (`.pklg`).
3. **Android Bluetooth HCI Snoop**: `adb bugreport` -> `btsnoop_hci.log` ->
   Wireshark filter `btatt.opcode == 0x52 || btatt.opcode == 0x12 || btatt.opcode == 0x1b || btatt.opcode == 0x1d`.
4. **Hardware Sniffer**: Nordic nRF52840 Dongle + Wireshark for over-the-air
   captures.

During capture, follow the **Single-Variable Matrix** with ~1 s pauses between
actions:
- Boolean toggle (OFF -> ON)
- Boundary sweep (0% -> 50% -> 100%)
- Independent axes (e.g. pure Red -> Green -> Blue)
- Identical repeat (same button twice -> isolates `seq` counter and checksum)

### Phase 4 — Decode Framing, Fields & Checksums
1. Feed captured frames into [ble_hex_diff.py](./scripts/ble_hex_diff.py) and
   inspect `--output /tmp/ble_diff.json`.
2. Separate **Transport Framing** (magic prefix, `seq`, total/chunk length,
   segmentation flag when `payload + header > MTU`) from **Application Payload**
   (command ID, mode, values, checksum).
3. Check endianness (`BE` vs `LE`) and bit-packing whenever two bounded values
   share 2 bytes (e.g. `hue 0..360` + `sat 0..100` -> `(hue << 7) | sat`).

### Phase 5 — Standalone Replay Verification
1. Kill the vendor app so the peripheral advertises freely.
2. Replay one exact captured frame verbatim over `TX` (after enabling `RX`
   notify and waiting for MTU settlement).
3. Mutate one decoded parameter via a fresh encoder and confirm the physical
   hardware reacts as expected. Always ask the user to confirm physical device
   state when no `RX` readback proves visual output.

### Phase 6 — Real-Time Streaming & BLE V-Sync (Optional)
If building live effects, games, or high-rate control loops:
1. Benchmark controller round-trip time (`RTT`) over 20 frames.
2. Do not blast frames on a blind timer faster than measured RTT (causes
   50–60% packet drops and TX FIFO bufferbloat).
3. Trigger the next frame from each incoming `RX` ACK notification
   (**Closed-Loop ACK Pacing / BLE V-Sync**) with a `2 × RTT` watchdog fallback,
   real elapsed `dt` integration, and single-packet payloads (`<= settledMTU`).

## Common Mistakes

- **Device missing from BLE scan**: Vendor app is still open on phone or Mac,
  holding the single-central BLE lock.
- **Long writes silently ignored**: Packet written during the first `20 B` MTU
  window before ATT MTU negotiation settles (`~450 ms`), or `WriteWithoutResponse`
  vs `WriteWithResponse` mismatch.
- **No reaction despite valid TX**: Device requires subscribing to `RX` notify
  (`CCCD 0x2902`) or sending a state/auth handshake before accepting commands.
- **Lag & stutter in live streaming**: Blind timer outpacing controller RTT;
  switch to closed-loop ACK pacing and isolate UI re-renders from RX callbacks.

# Universal Playbook: Capturing & Decoding TX/RX Traffic for Any Bluetooth (BLE) Device

[Web version](https://atakanargn.github.io/yaldir-led-controller/ble-guide.html) · [Türkçe](BLE_SNIFFING_PLAYBOOK.md) · **English** · [Yaldır Zengge Case Study](REVERSE_ENGINEERING_GUIDE.en.md) · [AI Skill (`SKILL.md`)](../.agents/skills/ble-protocol-decoder/SKILL.md)

A device-agnostic engineering playbook for discovering, capturing, decoding, and replaying Bluetooth Low Energy (BLE) `TX`/`RX` traffic from **any** BLE peripheral—smart lights, scales, thermometers, standing desks, keyboards, sensors, or wearables—using only standard OS tools and live wire observation.

> **Ethics & Scope:** Apply strictly to hardware you own using standard OS Bluetooth and packet-logging interfaces. Never decrypt, disassemble, or bypass vendor binary DRM.

---

## 1. The 6-Stage Pipeline

```mermaid
flowchart LR
    S1["1. BLE Scan\nAdvertising & ID"] --> S2["2. GATT & MTU\nTX/RX UUID Map"]
    S2 --> S3["3. Live Capture\nstderr / PacketLogger / HCI"]
    S3 --> S4["4. Hex Diff\nHeader, Len, Checksum, Fields"]
    S4 --> S5["5. Standalone Replay\nLive Verification"]
    S5 --> S6["6. RTT Benchmark\nACK Pacing & SDK/App"]
```

---

## 2. Stage 1 — Device Preparation & BLE Advertising Discovery

1. **Respect the Single-Central Lock**: Most BLE peripherals accept only one active central connection and stop advertising once connected. Force-quit all vendor apps on phones and desktops before scanning.
2. **Scan Nearby Peripherals**:
   ```bash
   swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift --scan --seconds 6 --output /tmp/ble_scan.json
   ```
   Cross-platform Python (`bleak`) alternative:
   ```python
   import asyncio
   from bleak import BleakScanner

   async def main():
       devices = await BleakScanner.discover(timeout=6.0, return_adv=True)
       for addr, (dev, adv) in devices.items():
           if adv.rssi > -75:
               print(addr, dev.name, adv.rssi, adv.service_uuids, adv.manufacturer_data, adv.service_data)

   asyncio.run(main())
   ```
3. **Inspect Advertising Clues**: Check local name prefixes, `Manufacturer Data` (first 2 LE bytes = Bluetooth SIG Company ID), `Service UUIDs`, and `Service Data` (often carries MAC, Product ID, firmware version, or live sensor broadcasts).

---

## 3. Stage 2 — GATT Enumeration & ATT MTU Negotiation

Inspect services, characteristics, properties, and settled MTU (`~450 ms` after connect):

```bash
swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift --inspect <PERIPHERAL_UUID> --output /tmp/gatt.json
```

Identify:
- **TX Characteristic** (`write` or `writeWithoutResponse`)
- **RX Characteristic** (`notify` or `indicate`, enabled via CCCD `0x2902`)
- **Settled ATT MTU** (`20 B` initially, typically negotiates to `182 B`–`512 B`)

---

## 4. Stage 3 — Capturing Live TX/RX Packets (4 Universal Methods)

1. **macOS Runtime `stderr` Capture (Fastest)**: Many mobile-on-macOS apps print outgoing/incoming BLE hex frames to `stderr`:
   ```bash
   open -n -a "<VendorApp>.app" --stderr /tmp/ble_app_stderr.log
   ```
2. **macOS PacketLogger (Official Apple Kernel-Level Trace)**: Part of *Additional Tools for Xcode* -> `File > New macOS Trace` -> inspect directly or open `.pklg` in Wireshark.
3. **Android Bluetooth HCI Snoop Log (Most Universal)**: Enable *Bluetooth HCI snoop log* in Developer Options -> toggle Bluetooth -> perform controlled tests -> pull via `adb bugreport` -> open `btsnoop_hci.log` in Wireshark with display filter:
   ```text
   btatt.opcode == 0x52 || btatt.opcode == 0x12 || btatt.opcode == 0x1b || btatt.opcode == 0x1d
   ```
4. **Hardware BLE Sniffer**: A Nordic **nRF52840 USB Dongle** + Wireshark nRF Sniffer passively captures unencrypted over-the-air BLE traffic between any two devices.

---

## 5. Stage 4 — Differential Capture & Byte Decoding

### Single-Variable Test Matrix
Pause ~1 second between actions and vary strictly one control at a time:
- **Boolean toggle**: ON -> OFF
- **Boundary sweep**: 0% -> 50% -> 100%
- **Independent axes**: Pure Red -> Green -> Blue (distinguishes RGB vs HSV immediately)
- **Duplicate action**: Press the identical button twice -> isolates sequence counters and checksums.

### Automated Hex Diff CLI (`ble_hex_diff.py`)
```bash
python3 .agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py \
  --frame "off=00 01 80 00 00 0e 0f 0b e0 01 00 24 00 00 00 00 00 00 00 00 00 00" \
  --frame "on=00 02 80 00 00 0e 0f 0b e0 01 00 23 00 00 00 00 00 00 00 00 00 00" \
  --output /tmp/diff.json
```

Quick field-identification checklist:
- Constant prefix across frames -> magic header / framing
- `+1` increment on duplicate sends -> sequence counter (`seq`)
- Scales with packet size -> payload/total length
- Changes whenever any payload byte changes -> checksum (`sum8`, `XOR`, `twos-complement`, `CRC-16/MODBUS`, `CRC-8`)
- Two bounded integers in 2 bytes -> bit-packed field (e.g. `(hue << 7) | sat`)

---

## 6. Stage 5 — Standalone Replay Verification

1. Terminate the vendor app completely.
2. Replay an exact captured packet verbatim to the `TX` characteristic.
3. Modify a single decoded parameter via your own encoder and verify the physical response.
4. If the peripheral stays silent, verify: write mode (`withResponse` vs `withoutResponse`), `CCCD` notification subscription, required init/handshake packet, and post-connect MTU wait.

---

## 7. Stage 6 — Real-Time Streaming, RTT Benchmark & BLE V-Sync

For live effects, games, or high-rate control:
1. Benchmark round-trip time (`RTT`) over 20 frames.
2. Avoid blind timers faster than device RTT (causes 50–60% packet drops and TX queue bufferbloat).
3. Drive the next frame directly off each incoming `RX` notification (**Closed-Loop ACK Pacing / BLE V-Sync**) backed by a `2 × RTT` watchdog timer.
4. Keep live frames under negotiated MTU so every frame fits in a single unsegmented write.

---

## 8. Use as an AI Agent Skill (`ble-protocol-decoder`)

This entire workflow is packaged as a ready-to-use agent skill with executable CLI helpers:
- Skill Definition: [`.agents/skills/ble-protocol-decoder/SKILL.md`](../.agents/skills/ble-protocol-decoder/SKILL.md)
- Scanner & GATT Inspector: [`.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift`](../.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift)
- Hex Diff & Checksum Analyzer: [`.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py`](../.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py)
- Capture Reference: [`.agents/skills/ble-protocol-decoder/references/capture_methods.md`](../.agents/skills/ble-protocol-decoder/references/capture_methods.md)

Install globally for Antigravity / Codex:
```bash
cp -R .agents/skills/ble-protocol-decoder ~/.gemini/config/skills/
```

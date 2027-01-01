# Step-by-Step Guide: Capturing & Decoding the Zengge BLE Protocol and Building Yaldır

[Web version](https://atakanargn.github.io/yaldir-led-controller/guide.html) · [Türkçe](REVERSE_ENGINEERING_GUIDE.md) · **English** · [Universal BLE Playbook](BLE_SNIFFING_PLAYBOOK.en.md) · [Home (README)](../README.en.md)

This guide walks through the full engineering journey behind **Yaldır**: how we powered up an addressable Zengge Bluetooth Low Energy (BLE) RGB LED strip (`JACK V0.1`, Product ID `0x004C`), discovered its GATT services, captured its live wire packets **without decrypting or disassembling any vendor binary**, decoded the `E5` command family byte-by-byte, solved BLE bufferbloat with closed-loop **BLE V-Sync**, and built a lightweight native macOS & iOS studio and 1D LED arcade on top of it.

> **Ethics & Scope Note:** All observations and tests were performed strictly on hardware owned by the author using standard OS Bluetooth and runtime logging facilities. No vendor binaries or assets are included in this repository.

---

## Contents

1. [What We Set Out to Build](#1-what-we-set-out-to-build)
2. [Step 1 — Powering Up & Discovering the BLE Advertisement](#2-step-1--powering-up--discovering-the-ble-advertisement)
3. [Step 2 — GATT Services, Characteristics & the MTU Gotcha](#3-step-2--gatt-services-characteristics--the-mtu-gotcha)
4. [Step 3 — Why Legacy Zengge Commands Failed](#4-step-3--why-legacy-zengge-commands-failed)
5. [Step 4 — How We Captured Live Wire Packets](#5-step-4--how-we-captured-live-wire-packets)
6. [Step 5 — Decoding the Raw Bytes (Bit-Level Breakdown)](#6-step-5--decoding-the-raw-bytes-bit-level-breakdown)
7. [Step 6 — Independent Live Verification Without the Vendor App](#7-step-6--independent-live-verification-without-the-vendor-app)
8. [Step 7 — Turning Raw Packets Into Yaldır (BLE V-Sync, Physics, Arcade & Architecture)](#8-step-7--turning-raw-packets-into-yaldır-ble-v-sync-physics-arcade--architecture)

---

## 1. What We Set Out to Build

### The Problem
Most affordable addressable BLE RGB LED strips (Zengge / SurpLife / Magic Home ecosystem) lock control behind a mobile app:
- On macOS, you are stuck with a heavy iPad/Flutter wrapper.
- There are no keyboard shortcuts, Menu Bar quick controls, localhost REST automation, Mac CPU/battery telemetry, Pomodoro light bars, or real-time LED games.
- Newer `Product 0x004C` strips use an undocumented command family, so existing open-source tools do not move the LEDs.

### The Goal (Core Purpose: Learning BLE Packet Decoding Hands-On)
The primary motivation behind this project is **learning and documenting how to inspect, capture, and decode an undocumented BLE protocol from first principles**—the macOS/iOS studio and 1D LED arcade are the working proof-of-concept built on that knowledge:
1. Inspect the controller's BLE advertising payload and GATT table.
2. Capture and verify the exact wire bytes for Power, Solid Color, Per-Segment Color, Hardware Animation, and Hardware Mic modes.
3. Bypass the vendor app completely and build zero-dependency native **macOS** and **iOS** apps (**Yaldır**) directly on Apple `CoreBluetooth`.

```mermaid
flowchart LR
    A["1. Power Up & BLE Scan"] --> B["2. Discover GATT & MTU"]
    B --> C["3. Capture Real TX/RX Packets"]
    C --> D["4. Decode Framing & HSV Bytes"]
    D --> E["5. Verify Live via Standalone Swift"]
    E --> F["6. BLE V-Sync Engine & Yaldır (macOS + iOS)"]
```

---

## 2. Step 1 — Powering Up & Discovering the BLE Advertisement

### Crucial Rule: Single-Central BLE Lock
When powered on, the LED controller advertises over BLE. However, it only accepts **one active BLE central connection at a time**:
- If the vendor app on a phone or Mac is already connected, the controller stops advertising and will not appear in scans.
- Always quit the vendor app completely before scanning or connecting from your own tool.

### Scanning With a Minimal CoreBluetooth Script
Without installing any third-party tools on macOS, a ~30-line `swift` script dumps nearby advertising names, Manufacturer Data, and Service Data:

```swift
import Foundation
import CoreBluetooth

final class Scanner: NSObject, CBCentralManagerDelegate {
    var cm: CBCentralManager!
    override init() {
        super.init()
        cm = CBCentralManager(delegate: self, queue: nil)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        if central.state == .poweredOn {
            central.scanForPeripherals(withServices: nil, options: nil)
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover p: CBPeripheral,
        advertisementData adv: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = p.name ?? "(unnamed)"
        let mfg = (adv[CBAdvertisementDataManufacturerDataKey] as? Data)?
            .map { String(format: "%02x", $0) }.joined() ?? ""
        let svc = (adv[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data])?
            .mapValues { $0.map { String(format: "%02x", $0) }.joined() } ?? [:]
        print("DEV | \(p.identifier) | name=\(name) | rssi=\(RSSI) | mfg=\(mfg) | svcData=\(svc)")
    }
}

let scanner = Scanner()
RunLoop.main.run(until: Date().addingTimeInterval(6))
```

### Real Captured Advertisement
Here is the exact scan output from our strip:

```text
DEV | 01234567-89AB-CDEF-0123-456789ABCDEF | name=JACK V0.1:AABBCCDDEEFF | rssi=-42
    | mfg=005a6123706650f0000050000000006400000001000000000000000100
    | svcData=["5A00": "6107ffeeddccbbaa004c1c030000"]
```

The 14-byte `0x5A00` Service Data acts as the hardware ID card:

| Byte Offset | Raw Hex | Decoded Value | Meaning |
| --- | --- | --- | --- |
| `0` | `61` | `0x61` | Status / device flag |
| `1` | `07` | `7` | **BLE Protocol Version (v7)** |
| `2..7` | `ff ee dd cc bb aa` | `AA:BB:CC:DD:EE:FF` | Device MAC address (byte-reversed; matches advertising name) |
| `8..9` | `00 4c` | `0x004C` (`76`) | **Product ID** (`AK001-ZJ21511` addressable strip) |
| `10` | `1c` | `28` | Firmware version |
| `11` | `03` | `3` | **LED Protocol Version (v3)** |
| `12..13` | `00 00` | `0x0000` | Extra flags |

This parser lives directly in [`ZenggeProtocol.parseServiceData(_:)`](../Sources/Yaldir/Models/ZenggeProtocol.swift).

---

## 3. Step 2 — GATT Services, Characteristics & the MTU Gotcha

Connecting via `centralManager.connect(peripheral)` and enumerating GATT reveals a minimal interface:

| Entity | UUID | Properties | Role |
| --- | --- | --- | --- |
| Primary Service | `0xFFFF` | Primary | Zengge control service |
| Write Characteristic | `0xFF01` | `WriteWithoutResponse` | Host-to-strip command writes (`TX`) |
| Notify Characteristic | `0xFF02` | `Notify` (CCCD `0x2902`) | Strip-to-host status & ACK notifications (`RX`) |

### The ATT MTU Negotiation Gotcha
Immediately after `didConnect`, CoreBluetooth temporarily reports `maximumWriteValueLength(for: .withoutResponse) == 20`. Within `~400–450 ms`, ATT MTU exchange completes and the write ceiling jumps to **`182 bytes`**.

- Sending 75-byte commands before MTU finishes negotiating causes silent truncation or drops.
- In [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift), we enable `0xFF02` notifications, wait `0.45 s` for MTU settlement, read the negotiated MTU (`182`), and immediately query state (`EA 81`).

### First Live Handshake (`EA 81`)
Writing a transport-wrapped `EA 81` (`cmdId = 0x0A`) immediately returned a 27-byte state payload on `0xFF02`:

```text
RX <- 04 03 80 00 00 1b 1c 15 ea 81 02 00 4c 03 23 70 66 50 f0 00 00 50 00 00 00 00 64 00 00 00 01 00 00 00 00
```

Seeing `00 4c` (Product ID 76), `23` (Power ON), and `00 64` (100 LEDs) confirmed we had a clean two-way BLE link.

---

## 4. Step 3 — Why Legacy Zengge Commands Failed

Testing previously documented community Zengge commands (`3B ...`, `E1 01`, `E1 03`) produced an informative dead-end:
- The controller acknowledged receipt by pushing `16 EA 81` on `0xFF02`.
- **Yet the physical LED strip did not change color or animation at all.**

Reason: `Product ID 0x004C` (`LED v3`) ignores legacy 4-byte `A1 H S V` `E1` color/scene commands and instead expects the newer **`E5`** command family. Rather than guessing byte layouts, we captured live wire traffic from a controlled session.

---

## 5. Step 4 — How We Captured Live Wire Packets

### Our Zero-Tool Capture Method: Runtime Stderr Logging (`open --stderr`)
Running the vendor app on Apple Silicon macOS revealed that its BLE layer prints every outgoing `write` (TX) and incoming `onNotifyRead` (RX) hex frame directly to standard error (`stderr`).

Without touching any binary or attaching any debugger, we launched it using macOS's standard `open` command with stderr redirected to a log file:

```bash
rm -f /tmp/zengge_stderr.log
open -n -a ZENGGE.app --stderr /tmp/zengge_stderr.log
```

We then performed isolated, single-variable interactions separated by ~1 second pauses so each action mapped cleanly to its timestamp:
1. Power button: **OFF** -> **ON**
2. Solid color picker: **Red** -> **Green** -> **Blue** -> **Warm White**
3. Brightness slider: **50%** -> **100%**
4. Built-in animation preset selection
5. Hardware microphone music mode ON -> OFF

### Exact Captured Log Snippet

```text
2026-12-29 00:00:15.343 ... ble bleVersion: 7
2026-12-29 00:00:15.343 ... ble mtu: 182
2026-12-29 00:00:15.343 ... ble命令 writeVersion: 0
2026-12-29 00:00:15.343 ... ble命令 长度: 75
2026-12-29 00:00:15.343 ... write: device==>ffeeddccbbaa cmdId==>11
                            payload==>{length = 67, bytes = 0xe5030000 00001422 44642244 64224464 ...}
2026-12-29 00:00:15.403 ... ble命令 update data :
                            04af8000001b1c16ea8102004c0323a30250f000006400000000640000000100000000
```

> **Universal Alternatives for Other BLE Devices:** If a different vendor app does not log BLE frames to stderr, two standard OS tools capture identical ATT traffic:
> 1. **macOS PacketLogger** (from Apple's *Additional Tools for Xcode*) for kernel-level Bluetooth HCI tracing.
> 2. **Android Bluetooth HCI Snoop Log** (`btsnoop_hci.log` via `adb bugreport`) opened in Wireshark with display filter `btatt.opcode == 0x52 || btatt.opcode == 0x1b`.

---

## 6. Step 5 — Decoding the Raw Bytes (Bit-Level Breakdown)

We broke the captured frames down into three distinct layers:

### Layer 1: Zengge Transport v0 Framing
Notice the length delta in the capture:
- `payload` length = **`67 bytes`**
- Total BLE write (`长度`) = **`75 bytes`**
- Difference = **`8-byte` Transport v0 header** (`writeVersion: 0`, `cmdId = 11 = 0x0B`).

#### Single-Frame Packet (`payload.count + 8 <= MTU`)
```text
Byte:   [ 0 ] [ 1 ] [ 2 ] [ 3 ] [   4   ] [   5   ] [    6    ] [   7   ] [ 8 ... ]
Field:   0x00   seq  0x80  0x00   len_hi    len_lo    len + 1     cmdId    payload
```
For the 67-byte `E5 03` payload: `00 <seq> 80 00 00 43 44 0B` (8 bytes) + 67 bytes = **75 bytes**.

#### Segmented Packet (`payload.count + 8 > MTU`)
A full 100-pixel hardware animation (`E5 02`) has a **`309-byte`** payload (`309 + 8 = 317 > 182`). Setting byte 0 to `0x40` splits it into `[182 B, 140 B]` spaced ~12 ms apart:

```text
First:  40 <seq> 00 00 <total_hi> <total_lo> <chunk+1> <cmdId> <payload[0 .. MTU-8]>
Middle: 40 <seq> <idx_hi>        <idx_lo>    <chunk>   <payload...>
Last:   40 <seq> <idx_hi | 0x80> <idx_lo>    <chunk>   <payload...>
```

### Layer 2: Compact 3-Byte HSV Packing (`22 44 64`)
After the 7-byte header `E5 03 00 00 00 00 14` (`0x14 = 20` segments), the 3-byte triplet `22 44 64` repeated 20 times:
- Byte 2 (`0x64` = `100`): **Value / Brightness** (`0..100`; dropped to `0x32` at 50%).
- Bytes 0–1 (`0x2244` = `8772`, binary `0010 0010 0100 0100`):
  - Hue (`0..360`) requires 9 bits (`2^9 = 512`), Saturation (`0..100`) requires 7 bits (`2^7 = 128`). Together: **`9 + 7 = 16 bits`**.
  - Top 9 bits: `8772 >> 7 = 68` -> **Hue = 68°**
  - Bottom 7 bits: `8772 & 0x7F = 68` -> **Saturation = 68%**

```swift
let packed = (hue << 7) | sat         // hue: 0..360, sat: 0..100
let hsHi   = UInt8((packed >> 8) & 0xFF)
let hsLo   = UInt8(packed & 0xFF)
let val    = UInt8(brightness)        // 0..100
```

| Color | Hue | Sat | Val | `(hue << 7) \| sat` | 3-Byte Hex |
| --- | --- | --- | --- | --- | --- |
| Red | `0°` | `100%` | `100%` | `0x0064` | `00 64 64` |
| Green | `120°` | `100%` | `100%` | `0x3C64` | `3C 64 64` |
| Cyan | `180°` | `100%` | `100%` | `0x5A64` | `5A 64 64` |
| Blue | `240°` | `100%` | `100%` | `0x7864` | `78 64 64` |
| Off Pixel | `0°` | `0%` | `0%` | `0x0000` | `00 00 00` |

### Layer 3: Complete Verified Command Table

| Command | `cmdId` | Payload Layout | Payload Size | Key Notes |
| --- | --- | --- | --- | --- |
| **Power ON / OFF** | `0x0B` | `E0 01 00 23` (ON) / `E0 01 00 24` (OFF) + `10 x 0x00` | 14 B (22 B framed) | Instant toggle |
| **Solid / 20-Zone** | `0x0B` | `E5 03 00 00 00 00 14` + `20 x (hs_hi hs_lo V)` | 67 B (75 B framed) | Fits in 1 MTU packet; ideal for live streaming |
| **Hardware Animation** | `0x0B` | `E5 02 00 <bri> <mode 1..12> <dir 1..6> <spd> 00 <N>` + `N x (hs_hi hs_lo V)` | `9 + 3N` B (100 LEDs = 309 B) | `dir=01` fwd, `02` rev, `03` center-out, **`05` = 60 FPS HW Bounce** |
| **Hardware Mic Music** | `0x0A` | `E1 05 <on> <bri> <mode> 00 <dir> <sens> [17x00] A1 00 00 00 06 [6x A1 hs_hi hs_lo V]` | 54 B | Exiting must restore `E5 03`, otherwise strip stays dark in silent `0x62` mode |
| **State Query** | `0x0A` | `EA 81` | 2 B | Triggers 27-byte `15/16 EA 81` notification on `0xFF02` |

#### `EA 81` State Notification Byte Map (27 Bytes)
```text
Byte:   0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 ...
Sample: ea 81 02 00 4c 03 23 a3 06 3c f0 00 00 64 00 00 00 00 64 ...
        └──┘  │  └──┘  │  │  │  │  │           │           └──┘
        Header│   PID  │  │  │  │  └─ Speed    └─ Bright.  └─ LED Count (0x0064 = 100)
              │(0x004C)│  │  │  └─ Sub-mode
              └─ Ver   │  │  └─ Mode (`0xA3` E5-03, `0x70` E5-02, `0x62` Mic)
                       │  └─ Power (`0x23` ON, `0x24` OFF)
                       └─ LED Protocol Version (`0x03`)
```

---

## 7. Step 6 — Independent Live Verification Without the Vendor App

With `ZENGGE.app` completely terminated, we ran a standalone Swift `CoreBluetooth` verification script sending `E5 03` (Red, Cyan, 20-Zone Rainbow), segmented `E5 02` (309B flow), and `E0 01` (Power OFF -> ON):

```text
TX [E503_RED]            single(75B, mtu=182)
RX <- 04 b1 80 00 00 1b 1c 16 ea 81 02 00 4c 03 23 a3 02 50 f0 00 00 64 ...
TX [E503_CYAN]           single(75B, mtu=182)
RX <- 04 b2 80 00 00 1b 1c 16 ea 81 02 00 4c 03 23 a3 02 50 f0 00 00 64 ...
TX [E503_RAINBOW_20SEG]  single(75B, mtu=182)
RX <- 04 b3 80 00 00 1b 1c 16 ea 81 02 00 4c 03 23 a3 02 50 f0 00 00 64 ...
TX [E502_FLOW_MODE06]    segmented([182, 140], totalPayload=309, mtu=182)
RX <- 04 b4 80 00 00 1b 1c 16 ea 81 02 00 4c 03 23 70 06 3c f0 00 00 5a ...
TX [POWER_OFF]           single(22B, mtu=182)
RX <- 04 b5 80 00 00 1b 1c 16 ea 81 02 00 4c 03 24 70 06 3c f0 00 00 5a ...
TX [POWER_ON]            single(22B, mtu=182)
RX <- 04 b6 80 00 00 1b 1c 16 ea 81 02 00 4c 03 23 70 06 3c f0 00 00 5a ...
```

Every physical transition happened instantaneously. The vendor app was no longer needed.

---

## 8. Step 7 — Turning Raw Packets Into Yaldır (BLE V-Sync, Physics, Arcade & Architecture)

Decoding `E5` unlocked two distinct modes of operation:
1. **On-Controller Engine (`E5 02`)**: Smooth **60 FPS** 100-pixel animations and hardware Bounce (`dir=05`) rendered locally on the LED microcontroller.
2. **20x1 Live Framebuffer (`E5 03`)**: Because a full 20-zone frame is only `75 bytes` (`<= 182 B` MTU), it fits in a single unsegmented write—turning the room's LED strip into a real-time 20-pixel display driven by macOS or iOS devices.

### Solving Real-Time Latency: Why Blind Timers Lagged
Our first live physics and arcade prototype pushed `E5 03` on a blind fixed timer (`30–70 ms`), causing visible stutter and input lag. Running a controlled hardware throughput benchmark pinpointed the root cause:

| Streaming Strategy | Frames Sent | Controller ACKs (`16 EA 81`) | Packet Loss | Average RTT | Result |
| --- | --- | --- | --- | --- | --- |
| **Blind Timer (`30 ms`)** | 20 frames (`596 ms`) | 8 / 20 | **60% dropped** | TX queue saturation | Severe bufferbloat & sluggish game input |
| **Closed-Loop BLE V-Sync** | 20 frames (`1.67 s`) | **20 / 20** | **0% dropped** | **83.4 ms** (`63–90 ms`, ~12–16 FPS) | Zero backlog, crisp control |

### The Fix: Closed-Loop BLE V-Sync
Every time the controller finishes rendering an `E5 03` frame, it pushes a `16 EA 81` notification on `0xFF02`. Treating that ACK as a **hardware V-Sync interrupt** completely eliminates TX bufferbloat:

```mermaid
sequenceDiagram
    participant Engine as Physics / Arcade Engine (dt)
    participant BLE as BLEManager (75B Zero-Alloc)
    participant LED as JACK V0.1 (0x004C)

    Engine->>BLE: 1. Compute frame using real elapsed dt
    BLE->>LED: TX 0xFF01: E5 03 (75 B single packet)
    Note over BLE: isLiveFrameInFlight = true (160ms watchdog)
    LED-->>BLE: RX 0xFF02: 16 EA 81 (frame committed, ~63-85ms)
    BLE->>Engine: frameStep()
    Engine->>BLE: 2. Immediately dispatch next frame
```

Four companion optimizations keep the app featherweight (`1.2 MB` native binary, `0.0%` idle CPU):
1. **Zero-Intermediate-Allocation Encoder (`encodeLiveSegmentsPacket`)**: Writes the 8-byte v0 header, 7-byte `E5 03` header, and 60-byte packed HSV directly into a single 75-byte `Data` buffer via `withUnsafeMutableBytes`.
2. **Real `dt` Physics & 160 ms Input Buffering**: Motion integrates true wall-clock `CACurrentMediaTime()` deltas regardless of BLE jitter, while arcade hits buffer for `160 ms` so keypresses between BLE frames never drop.
3. **Render Isolation**: Streaming ACKs bypass full SwiftUI view invalidation, updating only a single-pass `Canvas` strip preview; zero runtime Gaussian blur on backgrounds.
4. **Exclusive Mode Ownership (`claimExclusiveControl`)**: Switching between Solid, Segments, Live FX, Arcade, Smart Telemetry, Mic VU, or Pomodoro automatically halts competing stream loops.

### Code Map: From Wire Bytes to Full Ecosystem

| Layer | Source File | Responsibility |
| --- | --- | --- |
| **Protocol Codec** | [`ZenggeProtocol.swift`](../Sources/Yaldir/Models/ZenggeProtocol.swift) | `5A00` parser, `packHS`, `E0 01`, `E5 02`, `E5 03`, `E1 05`, `EA 81`, v0 segmentation, zero-alloc 75B encoder |
| **BLE & V-Sync Core** | [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift) | Auto-discovery/reconnect, MTU wait, throttled interactive drags, closed-loop ACK pacing + 160ms watchdog |
| **Live Physics Engine** | [`LiveEffectsEngine.swift`](../Sources/Yaldir/Engine/LiveEffectsEngine.swift) | 9 real-time `E5 03` physics & shader simulations (Bounce, Gravity, Collider, Fire, Matrix, Plasma, Heartbeat, Lightning, Strobe) |
| **1D LED Arcade** | [`LEDGameEngine.swift`](../Sources/Yaldir/Engine/LEDGameEngine.swift) | Physical strip LED Pong (1P/2P), Reflex Hunter, Tug of War, and Simon Color Memory |
| **Smart Telemetry & Audio** | [`SmartModesEngine.swift`](../Sources/Yaldir/Engine/SmartModesEngine.swift), [`MacAudioReactiveEngine.swift`](../Sources/Yaldir/Engine/MacAudioReactiveEngine.swift) | CPU/Battery gauges, 20-LED clock, 4-7-8 breathing, circadian solar, Morse beacon, and live `AVAudioEngine` mic VU |
| **Focus & Local API** | [`FocusTimerEngine.swift`](../Sources/Yaldir/Engine/FocusTimerEngine.swift), [`LocalAPIServer.swift`](../Sources/Yaldir/Server/LocalAPIServer.swift) | Physical Pomodoro bar, Sleep Fade, Sunrise, and loopback `127.0.0.1:55770` REST API |
| **iOS Companion & Motion** | [`iOS/IOSMotionEngine.swift`](../iOS/IOSMotionEngine.swift), [`iOS/`](../iOS/) | Shared core + `CoreMotion` gyro tilt ball, target catch, shake triggers, and Taptic haptics |

---

## Further Reading

- Turkish Primary Guide: [REVERSE_ENGINEERING_GUIDE.md](REVERSE_ENGINEERING_GUIDE.md)
- Main Documentation: [README.md](../README.md) · [README.en.md](../README.en.md)
- Prebuilt Universal macOS Release: [Releases](https://github.com/atakanargn/yaldir-led-controller/releases/latest)

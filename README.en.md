<div align="center">

<img src="assets/yaldir-logo.png" width="128" height="128" alt="Yaldır Logo" />

# yaldir-led-controller

[Türkçe](README.md) · **English**

**Ultra-lightweight native macOS & iOS studio, BLE V-Sync physics engine, and 1D LED arcade built directly on CoreBluetooth for Zengge `E5` addressable RGB LED strips.**

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B%20%7C%20iOS%2016%2B-000000?style=flat-square&logo=apple)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Protocol](https://img.shields.io/badge/BLE-Zengge%20E5%20%2F%20Product%200x004C-0082FC?style=flat-square&logo=bluetooth&logoColor=white)](#zengge-e5-ble-protocol)
[![Release](https://img.shields.io/badge/release-v1.0.0-18D4E8?style=flat-square)](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0)
[![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)](LICENSE)

Control your Bluetooth RGB LED strip directly from macOS and iPhone without vendor mobile wrappers, cloud accounts, or background bloat. Features real-time 20-zone physics simulations, playable physical LED strip games, Pomodoro progress lighting, Mac telemetry, and a local automation REST API.

[Download v1.0.0 macOS Universal (.dmg)](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0) · [Zengge Protocol Guide](docs/REVERSE_ENGINEERING_GUIDE.en.md) · [Universal BLE Playbook & AI Skill](docs/BLE_SNIFFING_PLAYBOOK.en.md)

<br />

<img src="screenshots/01-color-studio.png" width="840" alt="Yaldır Color Studio on macOS" />

</div>

---

## Screenshots

| 20 Hardware Animations (`E5 02`) | Live Bounce & Physics (`BLE V-Sync`) |
| :---: | :---: |
| ![Hardware Animations](screenshots/02-hardware-animations.png) | ![Live Bounce and Physics](screenshots/03-live-bounce-fx.png) |
| **1D LED Arcade (`LED Pong · 15 FPS`)** | **20-Zone Segment Painter (`E5 03`)** |
| ![1D LED Arcade Games](screenshots/04-led-games.png) | ![20-Zone Segment Painter](screenshots/05-segment-painter.png) |
| **Smart Mac Telemetry & Local REST API** | **Pomodoro Light Strip & Saved Scenes** |
| ![Smart Modes and Local REST API](screenshots/06-smart-modes-api.png) | ![Focus Timers and Saved Scenes](screenshots/07-focus-scenes.png) |

---

## Features

### Lighting Studio
- **Zero-Wrapper Direct CoreBluetooth** — Auto-discovers and reconnects to `JACK V0.1` / Zengge `0xFFFF` BLE controllers with automatic MTU negotiation (`182B`) and v0 segmented frame transport.
- **Interactive HSV Color Wheel** — GPU-cached 120 FPS color wheel with live HEX/RGB/HSV readouts, gradient brightness and saturation sliders, 5 white temperature presets (`2700K`–`7500K`), and 12 vivid swatches.
- **20 Creative Hardware Animations (`E5 02`)** — Full 100-pixel hardware scenes across *Ambient*, *Dynamic*, *Effects*, and *Party* categories (Northern Lights, Cyberpunk, Vaporwave 84, Sakura Breeze, Bioluminescence, Dual Laser, Matrix Code, Thunder Storm, Magma Flow, Starry Night, and more) plus a **Custom Studio** with 60 FPS native Hardware Bounce (`dir=05`) and engine modes `1–12`.
- **20-Zone Segment Painter (`E5 03`)** — Click or drag across a virtual 20-segment strip to paint individual LED zones, with Fill, Shift, Mirror, Eraser, master brightness, and 6 multi-zone presets.

### Live Physics & Bounce Engine (Closed-Loop BLE V-Sync)
Streams real-time 20-segment frames over `E5 03` using closed-loop ACK pacing (each `16 EA 81` notification triggers the next frame for zero bufferbloat and real-time `dt` physics):
- **Elastic Bounce** — 1–3 luminous balls bouncing across walls with impact sparks and automatic hue shifting.
- **Gravity Bounce** — Damped 1D gravity ball physics with automatic relaunch.
- **Particle Collider** — Opposing particles racing from both ends and colliding in a central shockwave burst.
- **Procedural Fire** — Real-time 20-zone thermal diffusion fireplace simulation.
- **Matrix Rain** — Decaying neon cyber droplets with bright white heads.
- **Aurora Plasma** — Multi-harmonic liquid interference waves.
- **Heartbeat Pulse** — Dual-beat (`lub-dub`) pulse radiating from center.
- **Lightning Storm** — Moody storm cloud canvas with sudden multi-segment electric flashes.
- **Dual Strobe** — Split red/blue synchronized strobe bursts.

### Playable 1D LED Arcade
Play physical games directly on your room's LED strip via BLE V-Sync:
- **LED Pong (1P Solo & 2P Duel)** — Defend the strike zone (`Space` / `A` Left, `L` Right). Perfect edge timing triggers a **SMASH** multiplier and escalates ball heat and speed. First to 5 wins in 2P Duel.
- **Reflex Hunter** — Catch a sweeping cursor inside a shrinking golden target zone (`Space`). Tracks personal high scores and lives.
- **Tug of War (1P vs Bot or 2P)** — Rapidly mash `A` vs `L` to drag the glowing light boundary across all 20 zones to your side.
- **Color Memory (Simon)** — Watch an escalating 4-zone color sequence flash across your strip and repeat it with keys `1–4` or touch pads.

### Smart Mac Telemetry, Wellness & Local REST API
- **Live CPU Load Meter** — Samples native macOS CPU load (`host_processor_info`) and renders a green-to-crimson thermal bar across all 20 LED zones.
- **Battery Charge Gauge** — Reads MacBook / iPhone battery percentage and AC charging state with a flowing charging wave.
- **Ambient LED Clock** — Displays wall-clock hours, minutes, and a gliding second hand across 20 LEDs.
- **4-7-8 Guided Breathing Coach** — Physical mindfulness coach: 4s ocean-cyan expansion (inhale), 7s shimmering hold, 8s soothing indigo contraction (exhale).
- **Circadian Solar Sync** — Automatically adapts color temperature (`2000K`–`5800K`) throughout the day.
- **Morse Code Light Beacon** — Type any message (`SOS`, `YALDIR`, custom text) to flash real International Morse Code across your room.
- **Dual-Source Music Reactive Sync** — **Mac / iPhone Microphone Live VU / Center Bass / Rainbow Beat / Fire Energy** (`AVAudioEngine` + BLE V-Sync) or built-in **Controller Hardware Mic** (`E1 05`).
- **Focus Timers & Saved Scenes** — Physical Pomodoro progress strip, auto-off Sleep Fade-Out, Sunrise simulation, and one-click Saved Scenes in both studio and Menu Bar.
- **Bilingual Live UI (`TR` / `EN`)** — Turkish primary, English secondary with instant live switching (`Cmd + Shift + L`).
- **Localhost HTTP Automation API (`127.0.0.1:55770`)** — Loopback-only REST server for Apple Shortcuts, Raycast, Stream Deck, and CI/CD alerts (`GET /status`, `POST /power`, `POST /color`, `POST /bounce`, `POST /flash`).

### iPhone / iOS Companion App (`Yaldir-iOS.xcodeproj`)
Shares 90% of the core engine with macOS and adds iPhone-exclusive features:
- **Gyro Tilt Ball & Target Catch (`CoreMotion`)** — Tilt your iPhone left and right to roll a glowing physics ball across your physical LED strip and catch golden targets.
- **Shake Trigger** — Shake your iPhone to pop a random vivid color or toggle Bounce mode.
- **2P Split-Thumb Touch Arcade & Taptic Haptics** — Split-screen touch Pong, Tug of War, Simon Color Memory, and 20-zone finger painting.

---

## Hardware Compatibility

| Field | Verified Device |
| --- | --- |
| Advertising Name | `JACK V0.1:1046D8C8AC80` |
| GATT Service | `0xFFFF` |
| Write Characteristic | `0xFF01` (`WriteWithoutResponse`, MTU `182`) |
| Notify Characteristic | `0xFF02` (`Notify`) |
| Service Data (`0x5A00`) | BLE v7, Product ID `0x004C` (`76`), FW `28`, LED v3 |
| Module / Pixels | `AK001-ZJ21511` · 100 addressable LEDs (20 virtual segments) |

---

## Quick Start

### 1. Prebuilt macOS Universal DMG (Apple Silicon + Intel)
1. Download **`Yaldir-1.0.0-macos-universal.dmg`** from [GitHub Releases](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0).
2. Drag **`Yaldir.app`** into **`Applications`**.
3. If macOS Gatekeeper flags the ad-hoc signed open-source build on first launch, run:
   ```bash
   xattr -cr /Applications/Yaldir.app
   ```
4. Launch **Yaldır** and grant Bluetooth permission.

### 2. Build From Source (macOS & iOS)

```bash
git clone https://github.com/atakanargn/yaldir-led-controller.git
cd yaldir-led-controller

# macOS app bundle
./build_app.sh && open Yaldir.app

# Universal DMG, ZIP & SHA256SUMS
./scripts/package_release.sh --universal

# Deploy to paired iPhone
./scripts/deploy_ios.sh
```

### Keyboard Shortcuts (macOS)

| Shortcut | Action |
| --- | --- |
| `Cmd + P` | Toggle LED power ON / OFF |
| `Cmd + B` | Start / stop Elastic Bounce Mode |
| `Cmd + Shift + L` | Switch UI language (`TR` / `EN`) |
| `Space` / `A` / `Left` | Primary action / Player 1 hit in LED Games |
| `L` / `Right` | Player 2 hit in LED Pong Duel & Tug of War |
| `1` / `2` / `3` / `4` | Color pads in Simon Color Memory |

---

## How It Was Built (Packet Capture & Protocol Guide)

Yaldır was built from scratch using standard BLE observation—without decrypting or disassembling any vendor binary:

1. **Power Up & BLE Discovery** — Scanned via CoreBluetooth (respecting the single-central BLE lock) to identify `JACK V0.1:1046D8C8AC80` and decode its 14-byte `0x5A00` Service Data (`BLE v7`, `Product ID 0x004C`, `LED v3`).
2. **GATT & MTU Settlement** — Mapped service `0xFFFF` (`0xFF01` TX / `0xFF02` RX) and discovered the ~450 ms ATT MTU negotiation window from `20B` up to `182B`.
3. **Live Packet Capture (`open --stderr`)** — When legacy `E1 01`/`E1 03` commands did not move the strip, we captured real TX/RX hex logs via `open -n -a ZENGGE.app --stderr /tmp/zengge_stderr.log` using isolated single-action tests.
4. **Bit-Level Decoding** — Dissected the 8-byte Transport v0 framing (`00 <seq> 80 00 ...`), 309B segmented animations (`40 <seq> ...`), and compact 3-byte HSV encoding (`packed = (hue << 7) | sat`).
5. **Standalone Verification** — Closed the vendor app and verified `E5 03`, `E5 02`, and `E0 01` live via independent Swift CoreBluetooth.
6. **BLE V-Sync & Yaldır** — Eliminated the `60%` packet drop observed under blind `30 ms` timers by pacing 75B zero-alloc `E5 03` frames strictly off `16 EA 81` hardware ACKs (`0%` loss, ~12–16 FPS), powering real-time physics, 1D LED games, telemetry, REST API, and iOS companion apps.

Read the complete walkthrough with real captured hex dumps, scanner code, byte maps, and architecture diagrams: **[docs/REVERSE_ENGINEERING_GUIDE.en.md](docs/REVERSE_ENGINEERING_GUIDE.en.md)** ([Türkçe](docs/REVERSE_ENGINEERING_GUIDE.md)).

### Universal BLE Decoding Playbook & AI Agent Skill (`ble-protocol-decoder`)

We also generalized the entire TX/RX capture and reverse-engineering workflow for **any** BLE peripheral (scales, sensors, bulbs, desks, wearables) and packaged it as a reusable AI Agent Skill:

- **Device-Agnostic BLE Playbook**: **[docs/BLE_SNIFFING_PLAYBOOK.en.md](docs/BLE_SNIFFING_PLAYBOOK.en.md)** ([Türkçe](docs/BLE_SNIFFING_PLAYBOOK.md)) — Covers advertising discovery, GATT/MTU probing, 4 universal capture channels (`open --stderr`, PacketLogger, Android `btsnoop_hci.log` + Wireshark, nRF52840), differential hex analysis, standalone replay, and closed-loop BLE V-Sync.
- **AI Agent Skill**: **[`.agents/skills/ble-protocol-decoder/SKILL.md`](.agents/skills/ble-protocol-decoder/SKILL.md)** with executable [`ble_scan.swift`](.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift) (CoreBluetooth scanner/GATT inspector) and [`ble_hex_diff.py`](.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py) (automated hex diff, sequence, length, bitpack & checksum analyzer).
  ```bash
  # Install globally for Antigravity / Codex or Claude Code
  cp -R .agents/skills/ble-protocol-decoder ~/.gemini/config/skills/
  ```

---

## Zengge `E5` BLE Protocol

Product `0x004C` (`symphonyE1` / BLE v7) uses compact 3-byte HSV entries (`packed = (hue << 7) | sat`, `V = 0..100`) under the **`E5`** family wrapped in Zengge v0 transport framing (`00 <seq> 80 00 <len_hi> <len_lo> <len+1> <cmdId> <payload>` single, `40 <seq> ...` segmented over MTU 182).

| Function | `cmdId` | Payload Format | Size |
| --- | --- | --- | --- |
| Power ON | `0x0B` | `E0 01 00 23 00 00 00 00 00 00 00 00 00 00` | 14 B |
| Power OFF | `0x0B` | `E0 01 00 24 00 00 00 00 00 00 00 00 00 00` | 14 B |
| Solid / 20-Zone Static | `0x0B` | `E5 03 00 00 00 00 14` + `20 x (hs_hi hs_lo V)` | 67 B |
| Hardware Animation | `0x0B` | `E5 02 00 <bri> <mode> <dir> <spd> 00 <N>` + `N x (hs_hi hs_lo V)` (`dir`: `01` fwd, `02` rev, `03` center-out, `05` bounce) | 9 + 3N B |
| Hardware Mic Music | `0x0A` | `E1 05 <on> <bri> <mode> 00 <dir> <sens> [17x00] A1 00 00 00 06 [6x A1 hs_hi hs_lo V]` | 54 B |
| State Query | `0x0A` | `EA 81` | 2 B |
| State Notification (`FF02`) | `0x15` / `0x16` | `EA 81 <ver> <pid_hi> <pid_lo> <ledVer> <power> <mode> <subMode> <speed> ... <bri> ... <ledCount_be16> ...` | 27 B |

---

## License

MIT License — see [LICENSE](LICENSE) for details.

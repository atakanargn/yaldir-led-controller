<div align="center">

<img src="assets/yaldir-logo.png" width="128" height="128" alt="Yaldır Logo" />

# yaldir-led-controller

**Ultra-lightweight native macOS studio, 1D LED arcade, and direct BLE controller for Zengge `E5` addressable RGB LED strips.**

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B%20%7C%20iOS%2016%2B-000000?style=flat-square&logo=apple)](https://www.apple.com/macos/)
[![Swift](https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Protocol](https://img.shields.io/badge/BLE-Zengge%20E5%20%2F%20Product%200x004C-0082FC?style=flat-square&logo=bluetooth&logoColor=white)](#zengge-e5-ble-protocol)
[![License](https://img.shields.io/badge/license-MIT-green?style=flat-square)](LICENSE)

Control your Bluetooth RGB LED strip directly from macOS without vendor mobile wrappers, cloud accounts, or background bloat. Features real-time 20-zone physics simulations, playable physical LED strip games, Pomodoro progress lighting, and full hardware animation support.

</div>

---

## Features

### Lighting Studio
- **Zero-Wrapper Direct CoreBluetooth** — Auto-discovers and reconnects to `JACK V0.1` / Zengge `0xFFFF` BLE controllers with automatic MTU negotiation (`182B`) and v0 segmented frame transport.
- **Interactive HSV Color Wheel** — Smooth 60 FPS color wheel with live HEX/RGB/HSV readouts, gradient brightness and saturation sliders, 5 white temperature presets (`2700K` to `7500K`), and 12 vivid swatches.
- **20 Creative Hardware Animations (`E5 02`)** — Full 100-pixel hardware scenes across *Atmosphere*, *Dynamic*, *Effect*, and *Party* categories (Aurora, Cyberpunk, Vaporwave 84, Sakura Breeze, Bioluminescence, Dual Laser, Matrix Code, Thunder Storm, Magma Flow, Starlight Twinkle, and more) plus a **Custom Studio** with selectable hardware engine modes (`1–12`), direction, speed, brightness, and 3-stop palettes.
- **20-Zone Segment Painter (`E5 03`)** — Paint individual LED zones by clicking or dragging across a virtual 20-segment strip, with Fill, Shift, Mirror, Eraser, master brightness, and 6 multi-zone presets.

### Live Physics & Bounce Engine (Closed-Loop BLE V-Sync)
Streams real-time 20-segment frames over `E5 03` using closed-loop ACK pacing (each `16 EA 81` notification triggers the next frame for zero bufferbloat and real-time `dt` physics) with configurable speed, brightness, trail decay, ball count (`1–3`), and color themes:
- **Elastic Bounce** — 1–3 luminous balls bouncing across walls with impact sparks and automatic hue shifting.
- **Gravity Bounce** — Damped 1D gravity ball physics with automatic relaunch.
- **Particle Collider** — Opposing particles racing from both ends and colliding in a central shockwave burst.
- **Procedural Fire** — Real-time thermal diffusion fireplace simulation.
- **Matrix Rain** — Decaying neon cyber droplets with bright white heads.
- **Aurora Plasma** — Multi-harmonic liquid interference waves.
- **Heartbeat Pulse** — Dual-beat (`lub-dub`) crimson pulse radiating from the center.
- **Lightning Storm** — Moody storm cloud canvas with sudden multi-segment electric discharges.
- **Dual Strobe** — Split red/blue synchronized strobe bursts.

### Playable 1D LED Arcade
Play physical games directly on your room's LED strip, mirrored live inside the macOS window with low-latency keyboard controls and BLE V-Sync:
- **LED Pong (1P Solo & 2P Duel)** — Defend the strike zone (`Space` / `A` for Left, `L` for Right). Perfect edge timing triggers a **SMASH** multiplier and escalates ball heat and speed. First to 5 wins in 2P Duel.
- **Reflex Hunter** — Catch a sweeping cursor inside a shrinking golden target zone (`Space`). Tracks personal high scores and lives.
- **Tug of War (1P vs Bot or 2P)** — Rapidly mash `A` vs `L` to drag the glowing light boundary across all 20 zones to your side.
- **Color Memory (Simon)** — Watch an escalating 4-zone color sequence flash across your physical LED strip and repeat it with keys `1–4` or on-screen pads.

### Smart Mac Telemetry, Wellness & Local REST API
- **Live CPU Load Meter** — Samples native macOS CPU load (`host_processor_info`) and renders a live green-to-crimson thermal bar across all 20 LED zones.
- **Battery Charge Gauge** — Reads MacBook battery percentage and AC charging state (`IOKit.ps`) with a flowing charging wave.
- **Ambient LED Clock** — Displays wall-clock hours, minutes, and a gliding white-magenta second hand directly across the strip.
- **4-7-8 Guided Breathing Coach** — Physical mindfulness light routine: 4s ocean-cyan expansion (inhale), 7s shimmering hold, 8s soothing indigo contraction (exhale).
- **Circadian Solar Sync** — Automatically adapts room color temperature (`2000K`–`5800K`) throughout the day.
- **Morse Code Light Beacon** — Type any text (`SOS`, `YALDIR`, custom messages) to flash real International Morse Code across your room.
- **Dual-Source Music Reactive Sync** — Choose between **Mac Desktop Microphone Live VU / Center Bass / Rainbow Beat / Fire Energy** (`AVAudioEngine` + BLE V-Sync) or the controller's **Built-in Hardware Mic** (`E1 05`).
- **Bilingual Live UI (`TR` / `EN`)** — Instant one-click Turkish and English interface switching (`Cmd + Shift + L`) across every tab, preset, game, and menu bar item.
- **Localhost HTTP Automation API (`127.0.0.1:55770`)** — Optional loopback-only REST server (`Network.framework`) for Apple Shortcuts, Raycast, Stream Deck, and CI/CD build alerts:
  - `GET /status` — Connection state, power, active mode, MTU, RSSI, color hex
  - `POST /power` — `{"on": true}` or toggle
  - `POST /color` — `{"hex": "#00E5FF"}` or `{"hue": 185, "sat": 100, "val": 90}`
  - `POST /bounce` — `{"effect": "elasticBounce" | "gravityBounce" | "particleCollider" | "proceduralFire" | ...}`
  - `POST /flash` — `{"hue": 120, "times": 3}` (notification/build alert flash that automatically restores previous lighting)

### Focus Timers, Saved Scenes & Desktop Integration
- **Pomodoro Progress Strip** — Converts your physical LED strip into an ambient 20-segment progress bar during focus blocks (`10/2`, `25/5`, `50/10` min) and transitions to gentle emerald breathing during breaks.
- **Sleep Fade-Out** — Gradually shifts toward warm ember and dims to off (`5`, `15`, `30`, `60` min) before sending hardware power off (`E0 01 00 24`).
- **Sunrise Simulation** — Organic warm-up curve from deep crimson through amber to daylight (`1`, `5`, `15` min).
- **Saved Scenes & Menu Bar Extra** — Persist favorite solid, segment, or animation setups and control power, brightness, colors, Bounce Mode, and scenes right from the macOS menu bar.
- **Live BLE Protocol Console** — Built-in TX/RX hex inspector in the studio footer for debugging and protocol exploration.

---

## Hardware Compatibility

Verified on live hardware:

| Field | Verified Device |
| --- | --- |
| Advertising Name | `JACK V0.1:1046D8C8AC80` |
| GATT Service | `0xFFFF` |
| Write Characteristic | `0xFF01` (`WriteWithoutResponse`, negotiated MTU `182`) |
| Notify Characteristic | `0xFF02` (`Notify`) |
| Service Data (`0x5A00`) | BLE v7, Product ID `0x004C` (`76`), FW `28`, LED v3 |
| Module / Pixel Config | `AK001-ZJ21511` · 100 addressable LEDs (20 virtual segments) |

Other Zengge BLE v7 controllers exposing service `0xFFFF` (`FF01`/`FF02`) and the `E5`/`E0`/`E1` Symphony protocol should work out of the box.

---

## Quick Start

### Requirements
- macOS 13.0+ (Apple Silicon or Intel)
- Swift 5.10+ (`xcode-select --install` or Xcode)
- Bluetooth enabled on your Mac

### Build & Run

```bash
git clone https://github.com/atakanargn/yaldir-led-controller.git
cd yaldir-led-controller

./build_app.sh
open Yaldir.app
```

### Release Packaging (DMG, ZIP & SHA-256)

Build a stripped whole-module-optimized release bundle, compressed `.dmg` drag-to-Applications installer, `.zip` archive, and `SHA256SUMS.txt` inside `dist/`:

```bash
./scripts/package_release.sh
# Optional universal binary (Apple Silicon + Intel):
./scripts/package_release.sh --universal
```

### iPhone / iOS App (Shared Core + CoreMotion + Haptics)

`yaldir-led-controller` includes a native **iOS 16+ SwiftUI app** (`Yaldir-iOS.xcodeproj`) sharing 90% of its protocol, BLE V-Sync, animation, and game engines with macOS, plus iPhone-exclusive features:
- **Gyro Tilt Ball & Target Catch (`CoreMotion`)** — Tilt your iPhone left and right to roll a glowing physics ball across all 20 physical LEDs and catch targets on your wall.
- **Shake-to-Trigger** — Shake your iPhone to pop a random vivid color or toggle Elastic Bounce with Taptic feedback.
- **Touch-First 2P Split-Thumb Arcade** — Play 2-player LED Pong and Tug of War with split thumb pads, plus Simon Color Memory and Reflex Hunter with `UIImpactFeedbackGenerator` haptics.
- **20-Zone Finger Painter & iPhone Mic VU** — Drag a finger across the strip to paint zones, stream iPhone microphone VU/bass visuals, or run iPhone battery, ambient clock, 4-7-8 breathing, and Morse beacon modes.

Deploy directly to a paired iPhone:

```bash
./scripts/deploy_ios.sh
# Or open Yaldir-iOS.xcodeproj in Xcode, pick your Team & iPhone, and press Run.
```

On first launch, grant macOS Bluetooth permission when prompted. Ensure any vendor mobile/desktop LED app is closed so the BLE peripheral is free to accept connections.

### Keyboard Shortcuts

| Shortcut | Action |
| --- | --- |
| `Cmd + P` | Toggle LED power ON / OFF |
| `Cmd + B` | Start / stop Elastic Bounce Mode |
| `Cmd + Shift + L` | Switch UI language (`TR` / `EN`) |
| `Space` / `A` / `Left` | Primary action / Player 1 hit in LED Games |
| `L` / `Right` | Player 2 hit in LED Pong Duel & Tug of War |
| `1` / `2` / `3` / `4` | Color pads in Simon Color Memory |

---

## Zengge `E5` BLE Protocol

Unlike older Zengge devices that use `E1 01`/`E1 03` (4-byte `A1 H S V` entries), Product `0x004C` (`symphonyE1` / BLE v7) uses compact 3-byte HSV entries under the **`E5`** command family wrapped in Zengge's v0 transport framing.

### Transport v0 Framing (`0xFF01`)

- **Single Frame** (`len + 8 <= MTU`):
  ```text
  00 <seq> 80 00 <len_hi> <len_lo> <len+1> <cmdId> <payload...>
  ```
- **Segmented Frame** (`len + 8 > MTU`, e.g. 309-byte `E5 02` over 182-byte MTU):
  ```text
  First:  40 <seq> 00 00 <total_hi> <total_lo> <chunk+1> <cmdId> <payload[0..MTU-8]>
  Middle: 40 <seq> <idx_hi> <idx_lo> <chunk_len> <payload...>
  Last:   40 <seq> <idx_hi | 0x80> <idx_lo> <chunk_len> <payload...>
  ```

### Compact HSV Packing

Every color entry uses 3 bytes (`hs_hi hs_lo V`):
```text
packed = (hue << 7) | saturation    // hue: 0..360, saturation: 0..100
hs_hi  = (packed >> 8) & 0xFF
hs_lo  = packed & 0xFF
V      = brightness                 // 0..100
```

### Verified Command Reference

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

## Project Structure

```text
yaldir-led-controller/
├── Package.swift
├── CHANGELOG.md
├── build_app.sh                      # WMO stripped release build, icon build & codesign
├── .github/workflows/build.yml       # macOS CI build & release artifact workflow
├── assets/
│   └── yaldir-logo.png               # Turkic 8-point Seljuk star emblem (Turkuaz & Yaldız)
├── scripts/
│   ├── generate_icon.swift           # Procedural macOS AppIcon.icns, logo & full-bleed iOS icon
│   ├── generate_ios_project.py       # Deterministic Yaldir-iOS.xcodeproj generator
│   ├── deploy_ios.sh                 # Build, sign, install & launch on paired iPhone
│   └── package_release.sh            # macOS DMG installer, ZIP archive & SHA256SUMS builder
├── Yaldir-iOS.xcodeproj/             # Native iOS 16+ Xcode project sharing Sources/Yaldir core
├── iOS/                              # Touch-first iPhone UI, CoreMotion gyro/shake & haptics
│   ├── YaldirIOSApp.swift
│   ├── IOSHaptics.swift
│   ├── IOSMotionEngine.swift         # Gyro Tilt Ball, Tilt Target Game & Shake trigger
│   ├── IOSRootView.swift
│   ├── IOSColorView.swift
│   ├── IOSAnimationsView.swift
│   ├── IOSLiveAndMotionView.swift
│   ├── IOSGamesView.swift            # 1P & 2P Split-Thumb Arcade + Simon Color Memory
│   └── IOSMoreView.swift             # 20-Zone Finger Painter, iPhone Mic VU, Smart, Focus
└── Sources/Yaldir/
    ├── YaldirApp.swift               # App entry point, WindowGroup, MenuBarExtra, shortcuts
    ├── Localization/
    │   └── Localization.swift        # Instant TR / EN bilingual string & preset translator
    ├── Models/
    │   ├── LEDModels.swift           # HSVColor, AnimationPreset catalog (20), SavedScene, telemetry
    │   ├── SavedSceneStore.swift     # Persistent UserDefaults scene library
    │   └── ZenggeProtocol.swift      # Zero-alloc live packet encoder, v0 framer, EA 81 parser
    ├── Bluetooth/
    │   └── BLEManager.swift          # CoreBluetooth central, auto-reconnect, MTU wait, BLE V-Sync
    ├── Engine/
    │   ├── LiveEffectsEngine.swift   # BLE V-Sync Bounce, Gravity, Collider, Fire, Matrix, Plasma
    │   ├── LEDGameEngine.swift       # LED Pong (1P/2P), Reflex Hunter, Tug of War, Color Memory
    │   ├── SmartModesEngine.swift    # CPU meter, battery gauge, ambient clock, 4-7-8, circadian, Morse
    │   ├── MacAudioReactiveEngine.swift # AVAudioEngine desktop mic VU & bass reactive engine
    │   └── FocusTimerEngine.swift    # Pomodoro progress strip, Sleep Fade, Sunrise routines
    ├── Server/
    │   └── LocalAPIServer.swift      # Loopback HTTP REST API (127.0.0.1:55770)
    └── Views/
        ├── MainView.swift            # Zero-blur dark studio shell, TR/EN toggle, BLE console
        ├── YaldirEmblem.swift        # Vector Turkic 8-point star Canvas emblem
        ├── SharedControls.swift      # Cross-platform HSV wheel, gradient slider & Canvas strip bar
        ├── AboutView.swift           # Cross-platform About screen & GitHub link
        ├── ColorControlView.swift    # GPU-cached HSV color wheel, sliders, whites, swatches
        ├── AnimationView.swift       # Hardware E5 02 preset gallery + custom studio
        ├── LiveFXView.swift          # Bounce & shader dashboard + single-pass Canvas 20-LED bar
        ├── GamesView.swift           # Keyboard-driven 1D LED arcade interface
        ├── SegmentPainterView.swift  # Drag-to-paint 20-zone strip canvas
        ├── SmartModesView.swift      # Telemetry, breathing, clock, Morse beacon & Local API
        ├── FocusView.swift           # Focus timers + saved scenes manager
        ├── MusicView.swift           # Dual-source Mac Mic VU & hardware mic rhythm controls
        └── MenuBarView.swift         # Native macOS menu bar quick controller
```

---

## License

MIT License — see [LICENSE](LICENSE) for details.

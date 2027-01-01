<div align="center">

<img src="assets/yaldir-logo.png" width="112" alt="Yaldır logo" />

# Yaldır

**A lightweight, open-source macOS and iOS app for Zengge Bluetooth LED strips.**
Colors, scenes, live effects and games played on the strip. No account, no cloud.

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-0e7490?style=flat-square&logo=apple)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![Release](https://img.shields.io/github/v/release/atakanargn/yaldir-led-controller?style=flat-square&label=release&color=18d4e8)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![MIT](https://img.shields.io/badge/license-MIT-e8c46a?style=flat-square)](LICENSE)

[Türkçe](README.md) · **English**

### [Download](https://github.com/atakanargn/yaldir-led-controller/releases/latest) · [Website](https://atakanargn.github.io/yaldir-led-controller/en.html) · [Changelog](CHANGELOG.md)

<img src="docs/img/02-livefx-en.webp" width="860" alt="Yaldır live effects screen" />

</div>

## Why Yaldır?

- **Small.** The universal app is about 3 MB with no third-party dependencies. Pure Swift and SwiftUI.
- **Direct.** It talks to the strip over Bluetooth by itself. No vendor app, account or internet needed.
- **Smooth.** Each frame is sent once the controller confirms the previous one, so effects never build up lag.
- **Open protocol.** The Zengge `E5` protocol was decoded from scratch and [documented step by step](https://atakanargn.github.io/yaldir-led-controller/guide.html).

## What does it do?

| Section | Contents |
| --- | --- |
| **Color** | HSV wheel, brightness, saturation, 5 whites, 12 quick colors |
| **Scenes** | 20 scenes run by the controller itself, plus a custom animation studio |
| **Bounce & FX** | Bounce, gravity, particle collider, fire, Matrix, plasma, heartbeat, lightning, strobe |
| **Games** | LED Pong (1–2 players), Reflex Hunter, Tug of War and Simon, played on the strip |
| **Zones** | Paint each of the strip's 20 zones |
| **Smart** | CPU load, battery, clock, 4-7-8 breathing, daylight, Morse code and a local API |
| **Focus** | Pomodoro, sleep fade, sunrise, saved scenes |
| **Music** | Reacts to the Mac microphone or the controller's own microphone |

## Screens

| Color | Scenes |
| :---: | :---: |
| ![Color](docs/img/01-color-en.webp) | ![Scenes](docs/img/03-animation-en.webp) |
| **Games** | **Smart modes** |
| ![Games](docs/img/04-games-en.webp) | ![Smart modes](docs/img/05-smart-en.webp) |

<sub>Screenshots use sample data.</sub>

## Compatible devices

Tested on real hardware: `JACK V0.1`, Product ID `0x004C`, BLE v7, 100 LEDs. Other Zengge controllers that use the same `E5` protocol and `0xFFFF` service are expected to work but have not been tested.

## Installation

### Homebrew

```bash
brew install --cask atakanargn/tap/yaldir && xattr -dr com.apple.quarantine /Applications/Yaldir.app
```

The first part installs Yaldır. The second removes the macOS first-launch block, which is needed because the app is not notarized by Apple. Run only the first part if you prefer to decide for yourself.

Then open Yaldır and allow **Bluetooth**. The strip accepts one connection at a time, so close the vendor app.

To update, use `upgrade` instead of `install`. To remove it, run `brew uninstall --cask yaldir`.

### DMG

1. Download the `.dmg` from the [latest release](https://github.com/atakanargn/yaldir-led-controller/releases/latest) and drag **Yaldır** to Applications.
2. The app is not notarized by Apple, so macOS blocks its first launch. Run once in Terminal:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Yaldir.app
   ```
3. Open Yaldır and allow **Bluetooth**.

Microphone access is only requested if you start the music mode with the Mac microphone.

## Building from source

Requires Swift 5.10 or later.

```bash
git clone https://github.com/atakanargn/yaldir-led-controller.git
cd yaldir-led-controller
./build_app.sh --install        # builds, signs, copies to /Applications
swift test                      # tests
./scripts/package_release.sh --universal   # DMG, ZIP and SHA-256
```

For iOS 16 or later, run `./scripts/deploy_ios.sh` or open `Yaldir-iOS.xcodeproj` in Xcode. The iOS version adds a tilt ball, shake-to-change and haptics.

## Local API

Turned on from the Smart tab and reachable only from this Mac: `http://127.0.0.1:55770`

| Request | Body |
| --- | --- |
| `GET /status` | – |
| `POST /power` | `{"on": true}`; toggles when empty |
| `POST /color` | `{"hex": "#00E5FF"}` or `{"hue": 185, "sat": 100, "val": 90}` |
| `POST /bounce` | `{"effect": "gravityBounce"}` |
| `POST /flash` | `{"hue": 120, "times": 3}`; then returns to the previous color |

```bash
curl -X POST http://127.0.0.1:55770/color -d '{"hex":"#00E5FF"}'
```

## Shortcuts

| Shortcut | Action |
| --- | --- |
| `⌘P` | Power on / off |
| `⌘B` | Start / stop Bounce |
| `⇧⌘L` | Turkish / English |
| `Space` / `A` / `←` | Main hit in games, player 1 |
| `L` / `→` | Player 2 |
| `1`–`4` | Simon colors |

## Learning the protocol

Yaldır started as a way to learn how to decode an undocumented BLE device.

- [Zengge `E5` guide](https://atakanargn.github.io/yaldir-led-controller/guide.html): packet capture, framing, color packing and the command table
- [General BLE decoding playbook](https://atakanargn.github.io/yaldir-led-controller/ble-guide.html): the same method for any device
- [`ble-protocol-decoder`](.agents/skills/ble-protocol-decoder/SKILL.md): a ready-made skill for AI assistants with a scanner and a hex diff tool

The first version was built with Google Antigravity and Gemini Neon in about 1.5 hours of active work.

## License

[MIT](LICENSE) © Atakan Argın

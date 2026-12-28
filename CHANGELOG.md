# Changelog

All notable changes to **yaldir-led-controller** are documented in this file.

## [1.0.0] - 2026-12-29

### Added
- Direct CoreBluetooth controller for Zengge BLE v7 (`Product 0x004C`) strips supporting `E0 01`, `E5 03`, `E5 02` (segmented MTU 182), `E1 05`, and `EA 81` state sync.
- Interactive HSV color wheel, brightness/saturation sliders, 5 white temperature presets, and 12 vivid swatches.
- 20 curated hardware animations (`E5 02`) with forward, reverse, center-out, and 60 FPS hardware bounce directions plus a Custom Animation Studio.
- Closed-loop BLE V-Sync live 20-zone physics and procedural effects engine (Elastic Bounce, Gravity Bounce, Particle Collider, Procedural Fire, Matrix Rain, Aurora Plasma, Heartbeat, Lightning Storm, Dual Strobe).
- Playable 1D LED Arcade directly on the physical strip: LED Pong (1P/2P), Reflex Hunter, Tug of War (Bot/2P), and Simon Color Memory.
- 20-zone drag-to-paint Segment Painter with Fill, Shift, Mirror, Eraser, and multi-zone presets.
- Smart Mac & Ambient Modes: Live CPU thermal meter, MacBook battery gauge, ambient LED clock, 4-7-8 guided breathing coach, circadian solar sync, and Morse code light beacon.
- Dual-source Music Sync: Mac desktop microphone real-time VU/bass reactive engine (`AVAudioEngine`) plus 12 built-in controller mic modes (`E1 05`).
- Focus & Automation routines: physical Pomodoro LED progress strip, Sleep Fade-Out, Sunrise Wake, and persistent Saved Scenes.
- Loopback HTTP REST API (`127.0.0.1:55770`) for Apple Shortcuts, Raycast, and CI/CD alert flashes.
- Live Turkish / English (`TR` / `EN`) UI switcher (`Cmd + Shift + L`) and macOS Menu Bar quick controller.
- Bespoke interwoven Turkic 8-point Seljuk star logo, stripped WMO release build, and automated DMG/ZIP/SHA-256 release packaging.

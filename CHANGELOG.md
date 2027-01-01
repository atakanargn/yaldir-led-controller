# Değişiklik Geçmişi / Changelog

**yaldir-led-controller** projesinin tüm önemli sürümleri burada belgelenir.
All notable changes to **yaldir-led-controller** are documented here.

---

## [1.1.0] - 2027-01-01

### Türkçe
**Düzeltmeler**
- Yerel API yanıtları istemciye ulaşmadan bağlantı kapanıyordu. Düzeltildi.
- Bağlantı koptuğunda duran canlı efekt ve oyunlar, yeniden bağlanınca kaldığı yerden sürer.
- Uygulamaya gömülü varsayılan cihaz kimliği kaldırıldı.

**Hız ve boyut**
- Canlı efektlerde her karede tüm pencere yerine yalnızca şerit önizlemesi çizilir.
- Cihaz bulunamazsa Bluetooth taraması 15 saniyede durur, artan aralıklarla yeniden denenir.
- Pencere görünmüyorken ve şerit bağlı değilken önizleme çalışmaz.
- Universal uygulama 3,8 MB'tan 2,7 MB'a, DMG 2,8 MB'tan 1,3 MB'a indi.

**Yeni**
- Homebrew ile kurulum, web sitesi ve otomatik testler.

### English
**Fixes**
- The local API closed the connection before its response reached the client. Fixed.
- Live effects and games that stopped when the connection dropped now continue after reconnecting.
- Removed a default device identifier that was built into the app.

**Speed and size**
- During live effects only the strip preview is redrawn on each frame, not the whole window.
- If no device is found, the Bluetooth scan stops after 15 seconds and retries at growing intervals.
- The preview does not run while the window is hidden and no strip is connected.
- The universal app went from 3.8 MB to 2.7 MB and the DMG from 2.8 MB to 1.3 MB.

**New**
- Homebrew installation, a website and automated tests.

---

## [1.0.0] - 2026-12-29

### Türkçe — Yenilikler
- **Doğrudan CoreBluetooth Zengge `E5` Motoru**: `Product 0x004C` (`JACK V0.1` / BLE v7) kontrolcüler için `E0 01` güç, `E5 03` 20 bölge sabit/canlı renk, `E5 02` parçalı (MTU 182) 100 piksel donanım animasyonu, `E1 05` dahili mikrofon ve `EA 81` durum senkronu.
- **Renk & Bölge Stüdyosu**: GPU önbellekli HSV renk çemberi, 5 beyaz tonu, 12 hızlı renk ve parmakla/fareyle 20 bölge şerit boyama.
- **20 Donanım Animasyonu (`E5 02`)**: İleri, geri, merkezden dışa ve 60 FPS donanım Bounce (`dir=05`) yönleri + Özel Animasyon Stüdyosu.
- **Kapalı Döngü BLE V-Sync Canlı Fizik & Bounce Motoru**: Elastic Bounce, Yerçekimi Bounce, Parçacık Çarpışması, Canlı Şömine, Matrix Yağmuru, Plazma Dalgası, Kalp Atışı, Şimşek Fırtınası ve Çakar.
- **1D LED Oyun Merkezi**: LED Pong (1P & 2P), Refleks Avcısı, Halat Çekme (Bot / 2P) ve Simon Renk Hafızası.
- **Akıllı Mac & Ortam Modları**: Canlı CPU termal barı, pil göstergesi, 20 LED ortam saati, 4-7-8 nefes rehberi, sirkadiyen gün ışığı ve Mors kodu feneri.
- **Çift Kaynaklı Müzik Senkronu & Odak Rutinleri**: macOS/iOS mikrofon canlı VU metre (`AVAudioEngine`) + kontrolcü mikrofonu (`E1 05`), fiziksel Pomodoro ilerleme şeridi, Uyku Sönümü, Gün Doğumu ve Kayıtlı Sahneler.
- **Yerel Otomasyon API (`127.0.0.1:55770`)**: Shortcuts, Raycast ve CI/CD bildirim flaşları için yerel HTTP REST sunucu.
- **iOS Uygulaması (`Yaldir-iOS.xcodeproj`)**: CoreMotion Jiroskop Eğim Topu, Salla-Değiştir, Taptic haptik ve 2 oyunculu dokunmatik arcade.
- **Marka, Dil & Paketleme**: Örgülü 8 köşeli Selçuklu yıldızı logosu, varsayılan **Türkçe (`TR`)** + canlı **İngilizce (`EN`)** dil desteği, Universal (`arm64 + x86_64`) `.dmg`, `.zip` ve `SHA256SUMS.txt` paketleri.

---

### English — Added
- **Direct CoreBluetooth Zengge `E5` Engine**: Full native support for `Product 0x004C` (`JACK V0.1` / BLE v7) including `E0 01` power, `E5 03` 20-zone static/streaming color, `E5 02` segmented 100-pixel hardware animations (`MTU 182`), `E1 05` built-in mic, and `EA 81` state sync.
- **Color & 20-Zone Studio**: GPU-cached HSV wheel, 5 white temperatures, 12 quick swatches, and drag-to-paint 20-zone Segment Painter.
- **20 Hardware Animations (`E5 02`)**: Forward, reverse, center-out, and 60 FPS native Hardware Bounce (`dir=05`) plus Custom Animation Studio.
- **Closed-Loop BLE V-Sync Live FX Engine**: Elastic Bounce, Gravity Bounce, Particle Collider, Procedural Fire, Matrix Rain, Aurora Plasma, Heartbeat, Lightning Storm, and Dual Strobe.
- **Playable 1D LED Arcade**: LED Pong (1P/2P), Reflex Hunter, Tug of War (Bot/2P), and Simon Color Memory.
- **Smart Mac & Ambient Modes**: Live CPU thermal bar, battery gauge, ambient LED clock, 4-7-8 guided breathing coach, circadian solar sync, and Morse code beacon.
- **Dual-Source Music Sync & Focus Routines**: macOS/iOS microphone live VU visualizer (`AVAudioEngine`) + hardware mic (`E1 05`), physical Pomodoro strip, Sleep Fade-Out, Sunrise Wake, and Saved Scenes.
- **Loopback HTTP REST API (`127.0.0.1:55770`)**: Local automation endpoints for Apple Shortcuts, Raycast, and CI/CD alert flashes.
- **iOS Companion App (`Yaldir-iOS.xcodeproj`)**: CoreMotion Gyro Tilt Ball, Shake trigger, Taptic haptics, and 2P split-thumb arcade.
- **Brand, i18n & Release Packaging**: Interwoven Turkic 8-point Seljuk star emblem, Turkish-primary (`TR`) with live English (`EN`) switcher, and Universal (`arm64 + x86_64`) `.dmg`, `.zip`, and `SHA256SUMS.txt` artifacts.

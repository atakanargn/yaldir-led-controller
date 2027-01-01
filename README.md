<div align="center">

<img src="assets/yaldir-logo.png" width="112" alt="Yaldır logosu" />

# Yaldır

**Zengge Bluetooth LED şeritleri için hafif, açık kaynak macOS ve iOS uygulaması.**
Renk, animasyon, canlı efekt ve şeritte oynanan oyunlar. Hesap ve bulut yok.

[![macOS 13+](https://img.shields.io/badge/macOS-13%2B-0e7490?style=flat-square&logo=apple)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![Sürüm](https://img.shields.io/github/v/release/atakanargn/yaldir-led-controller?style=flat-square&label=s%C3%BCr%C3%BCm&color=18d4e8)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![MIT](https://img.shields.io/badge/lisans-MIT-e8c46a?style=flat-square)](LICENSE)

**Türkçe** · [English](README.en.md)

### [İndir](https://github.com/atakanargn/yaldir-led-controller/releases/latest) · [Web sitesi](https://atakanargn.github.io/yaldir-led-controller/) · [Değişiklikler](CHANGELOG.md)

<img src="docs/img/02-livefx-tr.webp" width="860" alt="Yaldır canlı efekt ekranı" />

</div>

## Neden Yaldır?

- **Küçük.** Universal uygulama yaklaşık 3 MB, harici bağımlılık yok. Saf Swift ve SwiftUI.
- **Doğrudan.** Şeride Bluetooth ile kendisi bağlanır. Üretici uygulaması, hesap ya da internet gerekmez.
- **Akıcı.** Her kare, kontrolcü öncekini onaylayınca gönderilir; efektler gecikme biriktirmez.
- **Açık protokol.** Zengge `E5` protokolü sıfırdan çözüldü ve [adım adım belgelendi](https://atakanargn.github.io/yaldir-led-controller/rehber.html).

## Neler yapar?

| Bölüm | İçerik |
| --- | --- |
| **Renk** | HSV çemberi, parlaklık, doygunluk, 5 beyaz tonu, 12 hızlı renk |
| **Animasyon** | Kontrolcünün kendi çalıştırdığı 20 sahne ve özel animasyon stüdyosu |
| **Bounce & FX** | Sekme, yerçekimi, parçacık çarpışması, şömine, Matrix, plazma, kalp atışı, şimşek, çakar |
| **Oyunlar** | Şeritte oynanan LED Pong (1–2 kişi), Refleks Avcısı, Halat Çekme ve Simon |
| **Bölge** | Şeridin 20 bölgesini ayrı ayrı boyama |
| **Akıllı** | CPU yükü, pil, saat, 4-7-8 nefes, gün ışığı, Mors kodu ve yerel API |
| **Odak** | Pomodoro, uyku sönümü, gün doğumu, kayıtlı sahneler |
| **Müzik** | Mac mikrofonu ya da kontrolcünün kendi mikrofonuyla ritim |

## Ekranlar

| Renk | Animasyon |
| :---: | :---: |
| ![Renk](docs/img/01-color-tr.webp) | ![Animasyon](docs/img/03-animation-tr.webp) |
| **Oyunlar** | **Akıllı modlar** |
| ![Oyunlar](docs/img/04-games-tr.webp) | ![Akıllı modlar](docs/img/05-smart-tr.webp) |

<sub>Görüntülerde örnek veri kullanıldı.</sub>

## Uyumlu cihazlar

Gerçek donanımda denenen kontrolcü: `JACK V0.1`, Product ID `0x004C`, BLE v7, 100 LED. Aynı `E5` protokolünü ve `0xFFFF` servisini kullanan diğer Zengge kontrolcülerin de çalışması beklenir, ancak denenmedi.

## Kurulum

### Homebrew

```bash
brew install --cask atakanargn/tap/yaldir && xattr -dr com.apple.quarantine /Applications/Yaldir.app
```

İlk bölüm Yaldır'ı kurar. İkincisi macOS'in ilk açılış engelini kaldırır; uygulama Apple tarafından onaylı (notarized) olmadığı için gerekir. Kendiniz karar vermek isterseniz yalnızca ilk bölümü çalıştırın.

Sonra Yaldır'ı açın ve **Bluetooth** izni verin. Şerit aynı anda tek bağlantı kabul eder; üreticinin uygulaması kapalı olmalı.

Güncellerken `install` yerine `upgrade` yazın, kaldırmak için `brew uninstall --cask yaldir` kullanın.

### DMG

1. [Son sürümden](https://github.com/atakanargn/yaldir-led-controller/releases/latest) `.dmg` dosyasını indirip **Yaldır**'ı Uygulamalar'a sürükleyin.
2. Uygulama Apple tarafından onaylı (notarized) değil, macOS ilk açılışta engeller. Terminal'de bir kez çalıştırın:
   ```bash
   xattr -dr com.apple.quarantine /Applications/Yaldir.app
   ```
3. Yaldır'ı açın ve **Bluetooth** izni verin.

Mikrofon izni yalnızca Mac mikrofonuyla müzik modunu başlatırsanız sorulur.

## Kaynaktan derleme

Swift 5.10 ve üstü gerekir.

```bash
git clone https://github.com/atakanargn/yaldir-led-controller.git
cd yaldir-led-controller
./build_app.sh --install        # derler, imzalar, /Applications'a kopyalar
swift test                      # testler
./scripts/package_release.sh --universal   # DMG, ZIP ve SHA-256
```

iOS 16 ve üstü için `./scripts/deploy_ios.sh` çalıştırın ya da `Yaldir-iOS.xcodeproj` dosyasını Xcode'da açın. iOS sürümü ek olarak eğim topu, salla-değiştir ve titreşim içerir.

## Yerel API

Akıllı sekmesinden açılır, yalnızca bu Mac'ten erişilir: `http://127.0.0.1:55770`

| İstek | Gövde |
| --- | --- |
| `GET /status` | – |
| `POST /power` | `{"on": true}`; boşsa durumu değiştirir |
| `POST /color` | `{"hex": "#00E5FF"}` ya da `{"hue": 185, "sat": 100, "val": 90}` |
| `POST /bounce` | `{"effect": "gravityBounce"}` |
| `POST /flash` | `{"hue": 120, "times": 3}`; sonra önceki renge döner |

```bash
curl -X POST http://127.0.0.1:55770/color -d '{"hex":"#00E5FF"}'
```

## Kısayollar

| Kısayol | İşlev |
| --- | --- |
| `⌘P` | Gücü aç / kapat |
| `⌘B` | Bounce modunu başlat / durdur |
| `⇧⌘L` | Türkçe / İngilizce |
| `Space` / `A` / `←` | Oyunlarda ana vuruş, 1. oyuncu |
| `L` / `→` | 2. oyuncu |
| `1`–`4` | Simon renkleri |

## Protokolü öğrenmek

Yaldır, belgelenmemiş bir BLE cihazının nasıl çözüleceğini öğrenmek için başladı.

- [Zengge `E5` rehberi](https://atakanargn.github.io/yaldir-led-controller/rehber.html): paket yakalama, çerçeve yapısı, renk paketleme ve komut tablosu
- [Genel BLE çözümleme rehberi](https://atakanargn.github.io/yaldir-led-controller/ble-rehberi.html): aynı yöntem, herhangi bir cihaz için
- [`ble-protocol-decoder`](.agents/skills/ble-protocol-decoder/SKILL.md): yapay zekâ asistanları için hazır skill, tarayıcı ve hex karşılaştırma aracı

İlk sürüm Google Antigravity ve Gemini Neon ile yaklaşık 1,5 saat aktif çalışmada geliştirildi.

## Lisans

[MIT](LICENSE) © Atakan Argın

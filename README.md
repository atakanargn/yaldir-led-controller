<div align="center">

<img src="assets/yaldir-logo.png" width="128" height="128" alt="Yaldır Logo" />

# yaldir-led-controller

**Türkçe** · [English](README.en.md)

**Zengge `E5` adreslenebilir RGB LED şeridi üzerinden Bluetooth Low Energy (BLE) gelen/giden paketlerini yakalama, bit seviyesinde çözümleme ve bağımsız kontrolcü yazmayı uygulamalı öğrenme projesi — çıktısı olarak ultra hafif native macOS ve iOS uygulaması.**

[![Platform](https://img.shields.io/badge/platform-macOS%2013%2B%20%7C%20iOS%2016%2B-000000?style=flat-square&logo=apple)](https://github.com/atakanargn/yaldir-led-controller/releases/latest)
[![Swift](https://img.shields.io/badge/Swift-5.10%2B-F05138?style=flat-square&logo=swift&logoColor=white)](https://swift.org/)
[![Protokol](https://img.shields.io/badge/BLE-Zengge%20E5%20%2F%20Product%200x004C-0082FC?style=flat-square&logo=bluetooth&logoColor=white)](#zengge-e5-ble-protokolü)
[![Sürüm](https://img.shields.io/badge/sürüm-v1.0.0-18D4E8?style=flat-square)](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0)
[![Built With](https://img.shields.io/badge/Google%20Antigravity-Gemini%20Neon%20%C2%B7%20~1.5h%20aktif-8E75B2?style=flat-square)](https://antigravity.google/)
[![Lisans](https://img.shields.io/badge/lisans-MIT-green?style=flat-square)](LICENSE)

Bu proje, yalnızca bir LED kontrol uygulaması geliştirmek için değil; **belgelenmemiş bir Bluetooth Low Energy (BLE) cihazının gelen/giden (`TX`/`RX`) veri paketlerini binary kırmadan yakalamayı, protokolünü sıfırdan çözmeyi ve doğrudan `CoreBluetooth` ile kendi istemcisini yazmayı uygulamalı olarak öğrenmek** amacıyla oluşturuldu. Üretici uygulamalarına veya bulut hesaplarına bağlı kalmadan çalışan macOS ve iOS uygulamaları, canlı 20 bölge fizik motoru, 1D LED oyunları ve yerel REST API bu öğrenme sürecinin somut birer çıktısıdır.

> **Geliştirme Notu:** Bu proje **Google Antigravity** üzerinde **Gemini Neon** modeli ile aradaki beklemeler hariç **~1.5 saat aktif çalışma** süresinde (`1 sa 31 dk` aktif geliştirme / `41` commit — protokol keşfi, paket yakalama, macOS & iOS uygulamaları, BLE V-Sync, Universal DMG Release, TR/EN rehberler, AI Skill ve ekran görüntüleri dahil) geliştirildi.

[v1.0.0 macOS Universal (.dmg) İndir](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0) · [Zengge Protokol Rehberi](docs/REVERSE_ENGINEERING_GUIDE.md) · [Genel BLE Çözümleme & AI Skill](docs/BLE_SNIFFING_PLAYBOOK.md)

<br />

<img src="screenshots/01-color-studio.png" width="840" alt="Yaldır Renk Stüdyosu — macOS" />

</div>

---

## Ekran Görüntüleri

| 20 Donanım Animasyonu (`E5 02`) | Bounce & Canlı Fizik (`BLE V-Sync`) |
| :---: | :---: |
| ![Donanım Animasyonları](screenshots/02-hardware-animations.png) | ![Canlı Bounce ve Fizik Motoru](screenshots/03-live-bounce-fx.png) |
| **1D LED Oyun Merkezi (`LED Pong · 15 FPS`)** | **20 Bölge Şerit Boyama (`E5 03`)** |
| ![1D LED Oyun Merkezi](screenshots/04-led-games.png) | ![20 Bölge Şerit Boyama](screenshots/05-segment-painter.png) |
| **Akıllı Mac Telemetrisi & Yerel REST API** | **Pomodoro Odak Şeridi & Kayıtlı Sahneler** |
| ![Akıllı Modlar ve Yerel API](screenshots/06-smart-modes-api.png) | ![Odak Zamanlayıcıları ve Sahneler](screenshots/07-focus-scenes.png) |

---

## Projenin Asıl Amacı: BLE Paket Çözümleme Öğrenme Laboratuvarı

Bu depodaki macOS/iOS arayüzü, efektler ve 1D LED oyunları tek başına amaç değil; **gerçek bir BLE cihazının haberleşmesini baştan sona çözme pratiğinin** canlı birer demonstrasyonudur. Projeyi inceleyen biri şu mühendislik sürecini sıfırdan öğrenebilir ve kendi başka bir Bluetooth cihazına (akıllı lamba, terazi, termometre, sensör, klavye vb.) uygulayabilir:

1. **Cihazı Takma & BLE Scan** — Single-central BLE kilidine dikkat ederek CoreBluetooth scanner ile `JACK V0.1:1046D8C8AC80` cihazını ve 14-byte `0x5A00` Service Data'yı (`BLE v7`, `Product ID 0x004C`, `LED v3`) çözme.
2. **GATT & MTU Negotiation** — `0xFFFF` servisi altındaki `0xFF01` (`TX`) ve `0xFF02` (`RX`) characteristic'lerini çıkarma; bağlantıda ATT MTU'nun `20B`'den `182B`'ye yükselmesini (~450 ms) bekleme.
3. **Live Packet Capture (`open --stderr`)** — Legacy `E1 01`/`E1 03` komutları `0x004C` donanımında tepki vermeyince vendor app'in runtime `stderr` loglarını (`open -n -a ZENGGE.app --stderr /tmp/zengge_stderr.log`) izole aksiyonlarla kaydedip gerçek `E5` TX/RX hex akışını alma.
4. **Bit-Level Decoding** — 8-byte Transport v0 framing'i (`00 <seq> 80 00 ...`), 309B segmented animasyonları (`40 <seq> ...`) ve 3-byte compact HSV packing formülünü (`packed = (hue << 7) | sat`) çözme.
5. **Standalone Live Doğrulama** — Vendor app kapalıyken tek başına Swift CoreBluetooth ile `E5 03`, `E5 02` ve `E0 01` gönderip fiziksel tepkiyi doğrulama.
6. **Closed-Loop BLE V-Sync & Uygulama** — `30 ms` blind timer'da ölçülen `%60` packet drop'ı, her `16 EA 81` ACK notification'ını bekleyen **BLE V-Sync** (`%0` drop, ~12–16 FPS) ve 75B zero-alloc encoder ile çözüp üzerine macOS ve iOS uygulamasını kurma.

### Öğrenme Rehberleri ve Yapay Zeka Skill'i (`ble-protocol-decoder`)

- **Zengge `E5` Vaka Analizi (Adım Adım + Bölüm Başı Terim Sözlüğü)**: **[docs/REVERSE_ENGINEERING_GUIDE.md](docs/REVERSE_ENGINEERING_GUIDE.md)** ([English](docs/REVERSE_ENGINEERING_GUIDE.en.md))
- **Herhangi Bir BLE Cihaz İçin Genel TX/RX Çözümleme Rehberi**: **[docs/BLE_SNIFFING_PLAYBOOK.md](docs/BLE_SNIFFING_PLAYBOOK.md)** ([English](docs/BLE_SNIFFING_PLAYBOOK.en.md)) — Single-central kilidi, CoreBluetooth / `bleak` tarama, GATT & MTU tespiti, 4 evrensel yakalama yöntemi (`open --stderr`, PacketLogger, Android `btsnoop_hci.log` + Wireshark, nRF52840), differential hex diff, replay doğrulama ve BLE V-Sync.
- **Hazır AI Agent Skill Paketi**: **[`.agents/skills/ble-protocol-decoder/SKILL.md`](.agents/skills/ble-protocol-decoder/SKILL.md)** — Antigravity / Codex'te `.agents/skills/` altından otomatik algılanır; [`ble_scan.swift`](.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift) (BLE scanner & GATT/MTU CLI) ve [`ble_hex_diff.py`](.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py) (otomatik hex diff / sequence / length / checksum analizörü) içerir.
  ```bash
  # Tüm projelerde global kullanmak için (Antigravity / Codex veya Claude Code)
  cp -R .agents/skills/ble-protocol-decoder ~/.gemini/config/skills/
  ```

---

## Uygulama Özellikleri (Çözülen Protokol Üzerine İnşa Edilenler)

### Aydınlatma Stüdyosu
- **Doğrudan CoreBluetooth Bağlantısı** — `JACK V0.1` / Zengge `0xFFFF` BLE kontrolcülerini otomatik bulur, yeniden bağlanır, `182B` MTU anlaşması ve v0 parçalı paket gönderimini kendisi yönetir.
- **Etkileşimli HSV Renk Çemberi** — GPU önbellekli 120 FPS renk çemberi, canlı HEX/RGB/HSV değerleri, parlaklık ve doygunluk çubukları, 5 beyaz tonu (`2700K`–`7500K`) ve 12 hızlı renk paleti.
- **20 Yaratıcı Donanım Animasyonu (`E5 02`)** — *Atmosfer*, *Dinamik*, *Efekt* ve *Parti* kategorilerinde tam 100 piksellik donanım sahneleri (Kuzey Işıkları, Cyberpunk, Vaporwave 84, Sakura Rüzgarı, Biyolüminesans, Çift Lazer, Matrix Kodu, Şimşek Fırtınası, Lav Akışı, Yıldızlı Gece vb.) + 60 FPS donanım **Bounce (`dir=05`)** ve 1–12 arası donanım motor seçimi sunan **Özel Stüdyo**.
- **20 Bölge Şerit Boyama (`E5 03`)** — 20 bölgeli sanal şerit üzerinde tıklayıp sürükleyerek her bölgeyi ayrı boyayın; Doldur, Kaydır, Ayna, Silgi, ana parlaklık ve 6 hazır çok renkli tema.

### Canlı Fizik & Bounce Motoru (Kapalı Döngü BLE V-Sync)
Her `16 EA 81` donanım onayından sonra bir sonraki kareyi gönderen kapalı döngü BLE V-Sync mimarisiyle sıfır tampon kuyruğu ve gerçek zamanlı `dt` fiziği sunar:
- **Bounce (Sekme)** — Duvarlarda kıvılcım çıkarıp renk değiştiren 1–3 ışık topu.
- **Yerçekimi Bounce** — Gerçekçi sönümlü 1D yerçekimi zıplaması ve otomatik fırlatma.
- **Parçacık Çarpışması** — İki uçtan hızla gelip merkezde şok dalgası patlatan parçacıklar.
- **Canlı Şömine** — 20 bölgeli gerçek zamanlı ısıl yayılım alev simülasyonu.
- **Matrix Yağmuru** — Parlak beyaz başlı, yumuşak sönen dijital neon damlalar.
- **Plazma Dalgası** — Üç harmonikli sıvı ışık dalga girişimi.
- **Kalp Atışı** — Merkezden yayılan çift vuruşlu (`lub-dub`) nabız dalgası.
- **Şimşek Fırtınası** — Fırtına bulutu arka planında ani çok bölgeli elektrik çakmaları.
- **Çakar (Kırmızı/Mavi)** — İki yarım şerit senkron acil çakar.

### Oynanabilir 1D LED Oyun Merkezi
Doğrudan odanızdaki fiziksel LED şeridi üzerinde canlı oynanan, düşük gecikmeli klavye ve dokunmatik kontrollü oyunlar:
- **LED Pong (Tek & 2 Oyuncu)** — Vuruş alanını savunun (`Space` / `A` Sol, `L` Sağ). Kenarda tam zamanlama **SMASH** çarpanı verir, top ısınır ve hızlanır. 2P Düelloda ilk 5'e ulaşan kazanır.
- **Refleks Avcısı** — Kayan beyaz imleci daralan altın hedefin üzerinde yakalayın (`Space`). Yüksek skor ve can takibi yapar.
- **Halat Çekme (Bot veya 2 Oyuncu)** — `A` ve `L` tuşlarına hızla basarak 20 bölgedeki ışık sınırını kendi tarafınıza çekin.
- **Simon Renk Hafızası** — Şeritte 4 bölge halinde yanan renk dizisini izleyip `1–4` tuşları veya ekrandaki padlerle tekrarlayın.

### Akıllı Mac Telemetrisi, Sağlık & Yerel REST API
- **CPU Yükü Barı** — Native macOS işlemci yükünü (`host_processor_info`) yeşilden kırmızıya canlı termal bara dönüştürür.
- **Pil Göstergesi** — macOS / iOS cihaz pil yüzdesini ve şarj olurken akan enerji dalgasını gösterir.
- **Ortam Saati** — Saat, dakika ve kayan saniye noktasını doğrudan 20 LED şeritte gösterir.
- **4-7-8 Nefes Rehberi** — 4 sn turkuaz genişleme (nefes al), 7 sn ışıltılı tutma, 8 sn mor daralma (yavaşça ver) fiziksel nefes koçu.
- **Sirkadiyen Gün Işığı** — Günün saatine göre oda renk sıcaklığını (`2000K`–`5800K`) otomatik ayarlar.
- **Mors Kodu Feneri** — Yazdığınız herhangi bir metni (`SOS`, `YALDIR` vb.) gerçek Uluslararası Mors Kodu olarak yakar.
- **Çift Kaynaklı Müzik Senkronu** — **macOS / iOS Mikrofonu Canlı VU / Merkez Bas / Gökkuşağı Ritim / Ateş Enerjisi** (`AVAudioEngine` + BLE V-Sync) veya kontrolcünün **Dahili Donanım Mikrofonu** (`E1 05`).
- **Odak Zamanlayıcıları & Sahneler** — 20 LED'i fiziksel ilerleme çubuğuna çeviren **Pomodoro**, otomatik kapamalı **Uyku Sönümü**, **Gün Doğumu** simülasyonu ve menü çubuğundan tek tıkla çağrılan **Kayıtlı Sahneler**.
- **Canlı Çift Dil (`TR` / `EN`)** — Varsayılan dil Türkçe, üst bar veya `Cmd + Shift + L` ile yeniden başlatmadan İngilizce geçişi.
- **Yerel Otomasyon REST API (`127.0.0.1:55770`)** — Apple Shortcuts, Raycast, Stream Deck ve CI/CD build uyarıları için yalnızca yerel ağa açık opsiyonel HTTP sunucu:
  - `GET /status` — Bağlantı durumu, güç, aktif mod, MTU, RSSI, HEX renk
  - `POST /power` — `{"on": true}` veya güç değiştir
  - `POST /color` — `{"hex": "#00E5FF"}` veya `{"hue": 185, "sat": 100, "val": 90}`
  - `POST /bounce` — `{"effect": "elasticBounce" | "gravityBounce" | "particleCollider" | "proceduralFire" | ...}`
  - `POST /flash` — `{"hue": 120, "times": 3}` (uyarı flaşı atıp otomatik olarak önceki ışığa döner)

### iOS Uygulaması (Ortak Çekirdek + CoreMotion + Haptik)
`Yaldir-iOS.xcodeproj`, protokol ve motor kodunun %90'ını macOS ile paylaşır ve iOS'a özel özellikler ekler:
- **Jiroskop Eğim Topu & Hedef Yakalama (`CoreMotion`)** — Cihazı sağa sola eğerek ışık topunu gerçek LED şeritte yuvarlayın ve altın hedefleri yakalayın.
- **Salla-Değiştir** — Cihazı sallayarak anında rastgele renk veya Bounce modunu tetikleyin.
- **2 Oyunculu Dokunmatik Arcade & Taptic Haptik** — Bölünmüş ekran dokunmatik LED Pong, Halat Çekme, Simon Hafıza ve parmakla 20-bölge boyama.

---

## Donanım Uyumluluğu

Canlı donanım üzerinde doğrulanmıştır:

| Alan | Doğrulanan Cihaz |
| --- | --- |
| BLE Yayın Adı | `JACK V0.1:1046D8C8AC80` |
| GATT Servisi | `0xFFFF` |
| Yazma Karakteristiği | `0xFF01` (`WriteWithoutResponse`, MTU `182`) |
| Bildirim Karakteristiği | `0xFF02` (`Notify`) |
| Servis Verisi (`0x5A00`) | BLE v7, Product ID `0x004C` (`76`), FW `28`, LED v3 |
| Modül / Piksel | `AK001-ZJ21511` · 100 adreslenebilir LED (20 sanal bölge) |

`0xFFFF` (`FF01`/`FF02`) servisi ve `E5`/`E0`/`E1` Symphony protokolünü kullanan diğer Zengge BLE v7 kontrolcülerle de uyumludur.

---

## Kurulum & Çalıştırma

### 1. Hazır macOS Paketi (Universal: Apple Silicon + Intel)
1. [Releases sayfasından](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0) **`Yaldir-1.0.0-macos-universal.dmg`** dosyasını indirin.
2. DMG dosyasını açıp **`Yaldir.app`** uygulamasını **`Applications`** klasörüne sürükleyin.
3. Açık kaynak sürüm ad-hoc imzalı olduğundan ilk açılışta macOS Gatekeeper uyarısı çıkarsa terminalde bir kez çalıştırın:
   ```bash
   xattr -cr /Applications/Yaldir.app
   ```
4. **Yaldır** uygulamasını açın ve Bluetooth izni verin. Üretici LED uygulamasının kapalı olduğundan emin olun.

### 2. Kaynak Koddan Derleme (macOS)
Gereksinimler: macOS 13.0+, Swift 5.10+.

```bash
git clone https://github.com/atakanargn/yaldir-led-controller.git
cd yaldir-led-controller

./build_app.sh
open Yaldir.app
```

Universal `.dmg`, `.zip` ve `SHA256SUMS.txt` paketleri üretmek için:

```bash
./scripts/package_release.sh --universal
```

### 3. iOS'a Kurulum (iOS 16+)

```bash
./scripts/deploy_ios.sh
# Veya Yaldir-iOS.xcodeproj dosyasını Xcode'da açıp iOS cihazınızı seçerek Run basın.
```

### Klavye Kısayolları (macOS)

| Kısayol | İşlev |
| --- | --- |
| `Cmd + P` | LED gücünü Aç / Kapat |
| `Cmd + B` | Bounce modunu Başlat / Durdur |
| `Cmd + Shift + L` | Arayüz dilini değiştir (`TR` / `EN`) |
| `Space` / `A` / `Sol Ok` | Oyunlarda ana vuruş / 1. Oyuncu |
| `L` / `Sağ Ok` | 2. Oyuncu (LED Pong Düello & Halat Çekme) |
| `1` / `2` / `3` / `4` | Simon Renk Hafızası renk padleri |

---

## Zengge `E5` BLE Protokolü

`E1 01`/`E1 03` (4 byte `A1 H S V`) kullanan eski Zengge modellerinden farklı olarak Product `0x004C` (`symphonyE1` / BLE v7), Zengge v0 transport çerçevesi içinde 3 byte'lık kompakt HSV girişli **`E5`** komut ailesini kullanır.

### Transport v0 Çerçeveleme (`0xFF01`)

- **Tek Paket** (`len + 8 <= MTU`):
  ```text
  00 <seq> 80 00 <len_hi> <len_lo> <len+1> <cmdId> <payload...>
  ```
- **Parçalı Paket** (`len + 8 > MTU`, örn. 182B MTU üzerinde 309B `E5 02`):
  ```text
  İlk:   40 <seq> 00 00 <total_hi> <total_lo> <chunk+1> <cmdId> <payload[0..MTU-8]>
  Orta:  40 <seq> <idx_hi> <idx_lo> <chunk_len> <payload...>
  Son:   40 <seq> <idx_hi | 0x80> <idx_lo> <chunk_len> <payload...>
  ```

### Kompakt HSV Paketleme

Her renk girişi 3 byte'tır (`hs_hi hs_lo V`):
```text
packed = (hue << 7) | saturation    // hue: 0..360, saturation: 0..100
hs_hi  = (packed >> 8) & 0xFF
hs_lo  = packed & 0xFF
V      = brightness                 // 0..100
```

### Doğrulanmış Komut Tablosu

| İşlev | `cmdId` | Payload Formatı | Boyut |
| --- | --- | --- | --- |
| Güç Aç | `0x0B` | `E0 01 00 23 00 00 00 00 00 00 00 00 00 00` | 14 B |
| Güç Kapat | `0x0B` | `E0 01 00 24 00 00 00 00 00 00 00 00 00 00` | 14 B |
| Sabit / 20 Bölge | `0x0B` | `E5 03 00 00 00 00 14` + `20 x (hs_hi hs_lo V)` | 67 B |
| Donanım Animasyonu | `0x0B` | `E5 02 00 <bri> <mode> <dir> <spd> 00 <N>` + `N x (hs_hi hs_lo V)` (`dir`: `01` ileri, `02` geri, `03` merkez, `05` bounce) | 9 + 3N B |
| Donanım Mic Müzik | `0x0A` | `E1 05 <on> <bri> <mode> 00 <dir> <sens> [17x00] A1 00 00 00 06 [6x A1 hs_hi hs_lo V]` | 54 B |
| Durum Sorgusu | `0x0A` | `EA 81` | 2 B |
| Durum Bildirimi (`FF02`) | `0x15` / `0x16` | `EA 81 <ver> <pid_hi> <pid_lo> <ledVer> <power> <mode> <subMode> <speed> ... <bri> ... <ledCount_be16> ...` | 27 B |

---

## Proje Yapısı

```text
yaldir-led-controller/
├── Package.swift
├── README.md                         # Türkçe ana dokümantasyon
├── README.en.md                      # İngilizce dokümantasyon
├── CHANGELOG.md                      # Türkçe & İngilizce sürüm notları
├── docs/
│   ├── REVERSE_ENGINEERING_GUIDE.md    # Zengge E5 adım adım rehber + terim sözlüğü (TR)
│   ├── REVERSE_ENGINEERING_GUIDE.en.md # Zengge E5 step-by-step protocol guide (EN)
│   ├── BLE_SNIFFING_PLAYBOOK.md        # Herhangi bir BLE cihaz için genel TX/RX çözümleme rehberi (TR)
│   └── BLE_SNIFFING_PLAYBOOK.en.md     # Universal BLE TX/RX capture & decoding playbook (EN)
├── .agents/skills/ble-protocol-decoder/
│   ├── SKILL.md                        # Evrensel AI Agent BLE protokol çözümleme skill'i
│   ├── scripts/ble_scan.swift          # macOS CoreBluetooth BLE scanner & GATT/MTU CLI
│   ├── scripts/ble_hex_diff.py         # Otomatik hex diff, sequence, length & checksum analizörü
│   └── references/capture_methods.md   # PacketLogger, Android HCI snoop & Wireshark referansı
├── build_app.sh                      # WMO stripped macOS release derleme ve imzalama
├── .github/workflows/build.yml       # macOS CI derleme ve paketleme iş akışı
├── assets/
│   └── yaldir-logo.png               # Örgülü 8 köşeli Selçuklu yıldızı logosu (Turkuaz & Yaldız)
├── screenshots/                      # Gerçek macOS uygulama ekran görüntüleri (7 ekran)
├── scripts/
│   ├── generate_icon.swift           # macOS .icns, logo PNG ve tam-kare iOS ikonu üretici
│   ├── generate_ios_project.py       # Deterministik Yaldir-iOS.xcodeproj üretici
│   ├── deploy_ios.sh                 # Eşleşmiş iOS cihazına derleme, imzalama ve kurulum betiği
│   └── package_release.sh            # Universal DMG, ZIP ve SHA256SUMS paketleyici
├── Yaldir-iOS.xcodeproj/             # Ortak çekirdeği kullanan native iOS 16+ Xcode projesi
├── iOS/                              # Dokunmatik iOS arayüzü, CoreMotion jiroskop/salla ve haptik
└── Sources/Yaldir/                   # Ortak protokol, BLE V-Sync, motorlar ve macOS SwiftUI stüdyosu
```

---

## Lisans

MIT Lisansı — detaylar için [LICENSE](LICENSE) dosyasına bakın.

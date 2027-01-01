# Herhangi Bir Bluetooth (BLE) Cihazın Gelen/Giden Verilerini Yakalama ve Çözümleme Rehberi

[Web sürümü](https://atakanargn.github.io/yaldir-led-controller/ble-rehberi.html) · **Türkçe** · [English](BLE_SNIFFING_PLAYBOOK.en.md) · [Yaldır Zengge Vaka Analizi](REVERSE_ENGINEERING_GUIDE.md) · [AI Skill (`SKILL.md`)](../.agents/skills/ble-protocol-decoder/SKILL.md)

Bu rehber yalnızca LED şeritler için değil; **akıllı lamba, terazi, termometre, masa motoru, akıllı kilit, klavye, kulaklık veya sensör** gibi Bluetooth Low Energy (BLE) üzerinden çalışan **herhangi bir cihazın** gelen (`RX`) ve giden (`TX`) ham verilerini yakalayıp protokolünü baştan sona çözmek için genel bir mühendislik metodolojisidir.

> **Kapsam & Etik Kuralı:** Tüm adımlar yalnızca kendi sahip olduğunuz cihazlar üzerinde, binary kırma veya DRM aşma olmadan standart işletim sistemi BLE araçları ve paket gözlemi kullanılarak uygulanır.

---

## İçindekiler

1. [Genel Metodoloji (6 Aşamalı Pipeline)](#1-genel-metodoloji-6-aşamalı-pipeline)
2. [Aşama 1 — Cihazı Hazırlama ve BLE Advertising Keşfi](#2-aşama-1--cihazı-hazırlama-ve-ble-advertising-keşfi)
3. [Aşama 2 — GATT Tablosu ve ATT MTU Keşfi](#3-aşama-2--gatt-tablosu-ve-att-mtu-keşfi)
4. [Aşama 3 — Gelen/Giden (`TX`/`RX`) Paket Yakalama (4 Evrensel Yöntem)](#4-aşama-3--gelengiden-txrx-paket-yakalama-4-evrensel-yöntem)
5. [Aşama 4 — Differential Capture ve Raw Byte Çözümleme](#5-aşama-4--differential-capture-ve-raw-byte-çözümleme)
6. [Aşama 5 — Standalone Replay ile Canlı Doğrulama](#6-aşama-5--standalone-replay-ile-canlı-doğrulama)
7. [Aşama 6 — Gerçek Zamanlı Akış, RTT Benchmark ve BLE V-Sync](#7-aşama-6--gerçek-zamanlı-akış-rtt-benchmark-ve-ble-v-sync)
8. [Yapay Zeka Asistanına Otomatik Yaptırma (`ble-protocol-decoder` Skill)](#8-yapay-zeka-asistanına-otomatik-yaptırma-ble-protocol-decoder-skill)

---

## 1. Genel Metodoloji (6 Aşamalı Pipeline)

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Pipeline** | Birbirini besleyen sıralı işlem hattı. |
| **TX / RX** | Transmit (host cihazdan BLE cihazına giden veri) / Receive (BLE cihazından host'a dönen veri). |
| **Differential Capture** | Her seferinde yalnızca tek bir ayarı değiştirerek önceki ve sonraki paketlerin farkını alma tekniği. |
| **Replay** | Çözülen veya yakalanan ham byte paketini kendi kodundan cihaza geri gönderip aynı tepkiyi test etme. |

</details>

Hangi BLE cihazıyla çalışırsanız çalışın, güvenilir çözümleme sırası değişmez:

```mermaid
flowchart LR
    S1["1. BLE Scan\nAdvertising & ID"] --> S2["2. GATT & MTU\nTX/RX UUID Haritası"]
    S2 --> S3["3. Live Capture\nstderr / PacketLogger / HCI"]
    S3 --> S4["4. Hex Diff\nHeader, Len, Checksum, Alanlar"]
    S4 --> S5["5. Standalone Replay\nCanlı Doğrulama"]
    S5 --> S6["6. RTT Benchmark\nACK Pacing & SDK/App"]
```

---

## 2. Aşama 1 — Cihazı Hazırlama ve BLE Advertising Keşfi

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Single-Central Lock** | Çoğu BLE cihazı aynı anda tek bir mobil cihaz/bilgisayar bağlantısı kabul eder; bağlıyken görünmez olur. |
| **Advertising Packet** | Cihazın bağlanılmadan önce etrafa yayınladığı isim, servis UUID'si, Manufacturer Data ve Service Data içeren kısa paket. |
| **Manufacturer Data / Service Data** | Üreticinin advertising içine gömdüğü cihaz kimliği, MAC, firmware veya sensör değeri byte'ları. |
| **RSSI** | Sinyal gücü (dBm). Cihazı diğer onlarca BLE aygıtı arasından ayırmak için yakın mesafede `-35` ile `-55` arası aranır. |

</details>

### 1. Altın Kural: Başka Bağlantı Kalmasın
Cihazı prize takın veya açın; **üretici uygulamasını hem mobil cihazda hem bilgisayarda tamamen kapatın**. Aksi halde cihaz reklam (advertising) yayınını durdurur ve taramada çıkmaz.

### 2. Cihazı Tarama
Bu repodaki hazır [`ble_scan.swift`](../.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift) aracını macOS'ta doğrudan çalıştırabilirsiniz:

```bash
swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift --scan --seconds 6 --output /tmp/ble_scan.json
```

Linux / Windows / cross-platform için Python `bleak` eşdeğeri:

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

### 3. Advertising Verisinde Nelere Bakılır?
- **Device Name**: Genellikle model/MAC öneki taşır (`JACK V0.1:...`, `ELK-BLEDOM`, `Mi Scale`, `QN-Scale`).
- **Manufacturer Data**: İlk 2 byte (little-endian) Bluetooth SIG Company ID'dir (ör. `0x004C` Apple, `0x005A` Zengge). Bazı termometre ve teraziler ölçüm verisini bağlanmaya bile gerek kalmadan doğrudan buraya yazar.
- **Service UUIDs / Service Data**: Cihazın hangi özel protokolü kullandığını ele verir (ör. `0xFFFF`, `0xFFE0`, `0xFFF0`, `0x180F` Battery, `0x180D` Heart Rate).

---

## 3. Aşama 2 — GATT Tablosu ve ATT MTU Keşfi

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **GATT Table** | Cihazın sunduğu tüm Service, Characteristic ve Descriptor hiyerarşisi. |
| **Write / WriteWithoutResponse** | BLE katmanında onay bekleyen güvenli yazma / onay beklemeden yüksek hızlı yazma. |
| **Notify / Indicate** | Cihazın host'a veri itmesi (Notify onaysız hızlı, Indicate onaylı). |
| **CCCD (`0x2902`)** | Notify/Indicate yayınını açmak için `0x0100` veya `0x0200` yazılan standart descriptor. |
| **ATT MTU** | Tek pakette gönderilebilen maksimum byte sayısı (varsayılan `20B`; pazarlık sonrası `182B`–`512B`). |

</details>

Bulduğunuz cihazın UUID'sini verip tüm GATT tablosunu ve gerçek negotiated MTU değerini çıkarın:

```bash
swift .agents/skills/ble-protocol-decoder/scripts/ble_scan.swift --inspect <PERIPHERAL_UUID> --output /tmp/gatt.json
```

Çıktıda özellikle şu 3 parçayı işaretleyin:
1. **TX Characteristic**: `write` veya `writeWithoutResponse` özelliği olan özel UUID (genellikle `FF01`, `FFF1`, `FFE1`, `6E400002-...` Nordic UART).
2. **RX Characteristic**: `notify` veya `indicate` özelliği olan özel UUID (genellikle `FF02`, `FFF2`, `FFE2`, `6E400003-...`).
3. **Negotiated MTU**: Bağlandıktan ~400–500 ms sonra `maximumWriteValueLength` kaç byte'a çıkıyor? `20 byte` üstü komutlar MTU'yu aşarsa segmentation (parçalama) gerekir.

---

## 4. Aşama 3 — Gelen/Giden (`TX`/`RX`) Paket Yakalama (4 Evrensel Yöntem)

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **ATT Opcode** | BLE Attribute katmanındaki işlem kodu (`0x12` Write Request, `0x52` Write Command, `0x1B` Handle Value Notification). |
| **HCI Snoop Log** | Bluetooth donanımı ile işletim sistemi arasındaki tüm ham paketlerin kaydı (`btsnoop_hci.log`). |
| **`stderr` Capture** | Uygulamanın kendi teşhis loglarını dosyaya yönlendirerek harici sniffer olmadan TX/RX yakalama. |
| **Hardware Sniffer** | Havadaki (over-the-air) BLE radyo paketlerini pasif dinleyen USB donanım (ör. Nordic nRF52840 Dongle). |

</details>

Cihazınıza en uygun yakalama yöntemini yukarıdan aşağıya (en kolaydan en kapsamlıya) seçin:

### Yöntem 1 — macOS Runtime `stderr` Log Yakalama (En Hızlı)
Pek çok iPad/Flutter/React Native vendor uygulaması Apple Silicon Mac'te çalışırken kendi BLE write/notify loglarını doğrudan `stderr`'e yazar:

```bash
open -n -a "<VendorApp>.app" --stderr /tmp/ble_app_stderr.log
tail -f /tmp/ble_app_stderr.log
```

### Yöntem 2 — macOS PacketLogger (Resmi Apple Kernel-Level Capture)
Uygulama `stderr` logu basmıyorsa Apple'ın resmi **PacketLogger** aracı (*Additional Tools for Xcode*) tüm BLE ATT/HCI trafiğini sıfır müdahaleyle yakalar:
1. PacketLogger'ı açın -> `File > New macOS Trace`.
2. Vendor app ile cihaza bağlanıp test aksiyonlarını yapın.
3. Kaydı `.pklg` olarak kaydedin veya Wireshark ile açın.

### Yöntem 3 — Android Bluetooth HCI Snoop Log + Wireshark (En Evrensel)
Cihazın yalnızca telefon uygulaması varsa en güvenilir evrensel yöntemdir:
1. Android telefonda **Geliştirici Seçenekleri -> Bluetooth HCI snoop günlüğünü etkinleştir** seçeneğini açın (Bluetooth'u kapatıp açın).
2. Vendor app ile cihaza bağlanıp tek tek kontrollü test aksiyonlarını yapın.
3. Bilgisayardan `adb bugreport bugreport.zip` alın ve içindeki `FS/data/misc/bluetooth/logs/btsnoop_hci.log` dosyasını çıkarın.
4. Wireshark'ta açıp şu **display filter**'ı uygulayın:
   ```text
   btatt.opcode == 0x52 || btatt.opcode == 0x12 || btatt.opcode == 0x1b || btatt.opcode == 0x1d
   ```
   - `0x52`: Write Command (`WriteWithoutResponse` — TX)
   - `0x12`: Write Request (`WriteWithResponse` — TX)
   - `0x1b`: Handle Value Notification (`Notify` — RX)
   - `0x1d`: Handle Value Indication (`Indicate` — RX)

### Yöntem 4 — Donanımsal BLE Sniffer (nRF52840 Dongle)
Android/macOS uygulaması olmayan veya sadece fiziksel kumanda/iki cihaz arası konuşan BLE bağlantıları için ~\$10'lık **Nordic nRF52840 USB Dongle** + Wireshark nRF Sniffer eklentisi havadaki tüm şifresiz BLE paketlerini pasif olarak yakalar.

---

## 5. Aşama 4 — Differential Capture ve Raw Byte Çözümleme

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Differential Analysis (Hex Diff)** | Sadece tek bir ayarı değiştirilmiş iki veya daha fazla paketi alt alta koyup hangi byte'ların değiştiğini bulma. |
| **Sequence Counter (`seq`)** | Her pakette 1 artan sayaç byte'ı (`01, 02, 03...`). |
| **Length Field** | Paket veya payload uzunluğunu taşıyan 1 veya 2 byte'lık alan. |
| **Checksum / XOR / CRC-16** | Paketin bozulmadığını doğrulamak için sona eklenen kontrol toplamı byte'ları. |
| **Endianness (Big vs. Little)** | 16-bit/32-bit sayıların yüksek byte'ının önce (`BE: 0x00 0x64 = 100`) veya sonra (`LE: 0x64 0x00 = 100`) gelmesi. |
| **Bit-Packed Field** | Birden fazla küçük değerin (ör. 9-bit Hue + 7-bit Saturation) tek 16-bit alana sıkıştırılması. |

</details>

### 1. Tek Değişken Kuralı (Controlled Matrix)
Yakalama yaparken asla rastgele tuşlara basmayın. Her aksiyon arasında ~1 saniye bekleyerek şu test matrisini kaydedin:
- **İkili (Boolean) Test**: Aç -> Kapat (tek bir byte'ın `01/00` veya `23/24` değiştiğini hemen görürsünüz).
- **Uç Değer (Boundary) Testi**: Bir kaydırıcıyı `%0` -> `%50` -> `%100` yapın (`0x00`, `0x32`, `0x64` veya `0x00`, `0x80`, `0xFF`).
- **Bağımsız Kanal Testi**: Renk cihazlarında sırayla saf **Kırmızı**, **Yeşil**, **Mavi** seçin (RGB mi `FF 00 00`, yoksa HSV mi hemen ortaya çıkar).
- **Aynı Komutu 2 Kez Gönderme**: Hiçbir ayarı değiştirmeden aynı tuşa iki kez basın — değişen tek byte(lar) **sequence counter** ve ona bağlı **checksum**'dır!

### 2. Otomatik Hex Diff Aracı (`ble_hex_diff.py`)
Yakaladığınız hex paketlerini bu repodaki [`ble_hex_diff.py`](../.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py) betiğine vererek sabit header'ları, artan sequence byte'larını, uzunluk alanlarını ve olası checksum/CRC algoritmalarını anında tespit edin:

```bash
python3 .agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py \
  --frame "off=00 01 80 00 00 0e 0f 0b e0 01 00 24 00 00 00 00 00 00 00 00 00 00" \
  --frame "on=00 02 80 00 00 0e 0f 0b e0 01 00 23 00 00 00 00 00 00 00 00 00 00" \
  --output /tmp/diff.json
```

### 3. Protokol Alanlarını Tanıma Kopya Kağıdı

| Gözlem | Büyük İhtimalle Nedir? |
| --- | --- |
| Tüm paketlerde hep aynı ilk 1–4 byte (`AA 55`, `7E 00`, `00 .. 80 00`) | **Magic Header / Framing Prefix** |
| Aynı komutu 2 kez yollayınca `+1` artan byte | **Sequence Counter (`seq`)** |
| Paket boyu büyüyünce aynı oranda büyüyen byte | **Payload / Total Length** |
| Sadece tek değer değişince sondaki 1–2 byte da değişiyorsa | **Checksum** (sırayla dene: `sum & 0xFF`, `XOR`, `0x100 - sum`, `CRC-16/MODBUS`, `CRC-8/MAXIM`) |
| 0..360 ve 0..100 gibi iki değer 2 byte'a sığmışsa | **Bit-Packed Field** (ör. `(hue << 7) \| sat`) |
| `0x00 0x64` = 100 veya `0x64 0x00` = 100 | **Big-Endian** vs **Little-Endian** 16-bit tam sayı |

---

## 6. Aşama 5 — Standalone Replay ile Canlı Doğrulama

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Standalone Replay** | Vendor app tamamen kapalıyken kendi minimal kodundan yakalanan/üretilen paketi doğrudan cihaza yollama. |
| **Init / Handshake Sequence** | Bazı cihazların komut kabul etmeden önce bağlantı başında beklediği açılış/sorgu paketi. |

</details>

1. Vendor app'i tamamen kapatın.
2. İlk önce **değiştirmeden birebir yakalanmış** bir paketi (ör. Power OFF/ON) kendi Swift `CoreBluetooth` veya Python `bleak` kodunuzla `TX` characteristic'ine yazın.
3. Cihaz tepki veriyorsa bir parametreyi değiştirip (ör. yeni renk veya parlaklık %50) kendi encoder'ınızın ürettiği paketi test edin.
4. **Eğer cihaz hiç tepki vermiyorsa 4 şeyi kontrol edin:**
   - `Write` (`withResponse`) yerine `WriteWithoutResponse` (veya tam tersi) mi gerekiyor?
   - `RX` notify (`CCCD 0x2902`) açılmadan cihaz komutları reddediyor mu?
   - Bağlantı başında bir `handshake` / `auth` / `query` paketi bekliyor mu?
   - MTU negotiation tamamlanmadan (`~450 ms`) büyük paket mi yollandı?

---

## 7. Aşama 6 — Gerçek Zamanlı Akış, RTT Benchmark ve BLE V-Sync

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **RTT (Round-Trip Time)** | Paketin gönderilmesi ile cihazdan `RX` onay/durum yanıtının dönmesi arasındaki toplam süre (ms). |
| **Bufferbloat** | Cihazın işleyebileceğinden hızlı paket basılması sonucu BLE gönderim kuyruğunun şişip gecikme biriktirmesi. |
| **Closed-Loop ACK Pacing** | Sabit zamanlayıcı yerine cihazdan dönen her `RX` bildirimiyle bir sonraki paketi tetikleme (BLE V-Sync). |
| **Watchdog Timer** | Bir `RX` bildirimi havada kaybolursa akışın kilitlenmesini önleyen güvenli zaman aşımı. |

</details>

Eğer cihazı canlı animasyon, oyun, müzik senkronu veya gerçek zamanlı sensör kontrolü için yüksek frekansta sürecekseniz:
1. **Önce RTT Ölçün**: 20 paket gönderip her birinin `RX` dönüş süresini ölçün.
2. **Blind Timer Kullanmayın**: Örneğin cihazın ortalama RTT'si `70–85 ms` iken `30 ms` timer ile basarsanız paketlerin `%50–60`'ı düşer ve kuyruk şişer.
3. **Closed-Loop Pacing + Watchdog Kurun**: `isFrameInFlight = true` yapıp `RX` notification gelince bir sonraki frame'i üretin; `2 × RTT` (~160 ms) watchdog ile tek paket düşse bile akışı canlı tutun.
4. **Segmentation'dan Kaçının**: Canlı akış paketiniz negotiated MTU'nun altında kalırsa (ör. `75 B <= 182 B`) her frame tek BLE yazımında gider.

---

## 8. Yapay Zeka Asistanına Otomatik Yaptırma (`ble-protocol-decoder` Skill)

Bu rehberdeki tüm iş akışı, çalıştırılabilir scanner ve hex-diff araçlarıyla birlikte hazır bir **AI Agent Skill** paketine dönüştürüldü:

- Skill Dosyası: [`.agents/skills/ble-protocol-decoder/SKILL.md`](../.agents/skills/ble-protocol-decoder/SKILL.md)
- macOS CoreBluetooth Scanner CLI: [`.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift`](../.agents/skills/ble-protocol-decoder/scripts/ble_scan.swift)
- Otomatik Hex Diff & Checksum Analizörü: [`.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py`](../.agents/skills/ble-protocol-decoder/scripts/ble_hex_diff.py)
- Yakalama Referansları: [`.agents/skills/ble-protocol-decoder/references/capture_methods.md`](../.agents/skills/ble-protocol-decoder/references/capture_methods.md)

### Başka Projelerde veya Global Kurulum

| AI Ajan / CLI | Proje İçi (Local) | Tüm Projeler (Global) |
| --- | --- | --- |
| **Antigravity / Codex** | `.agents/skills/ble-protocol-decoder/` *(otomatik algılanır)* | `~/.gemini/config/skills/ble-protocol-decoder/` |
| **Claude Code** | `.claude/skills/ble-protocol-decoder/` | `~/.claude/skills/ble-protocol-decoder/` |
| **Gemini CLI** | `.gemini/skills/ble-protocol-decoder/` | `~/.gemini/skills/ble-protocol-decoder/` |
| **OpenCode** | `.opencode/skills/ble-protocol-decoder/` | `~/.config/opencode/skills/ble-protocol-decoder/` |

Global kopyalamak için tek komut:
```bash
cp -R .agents/skills/ble-protocol-decoder ~/.gemini/config/skills/
```

Örnek kullanım prompt'u:
> *"Masanın altındaki Bluetooth akıllı termometrenin / LED şeridin / akıllı terazinin gelen giden BLE paketlerini yakalayıp protokolünü çöz ve kontrol betiği yaz."*

# Zengge BLE LED Şeridini Çözümleme ve Yaldır'ı Sıfırdan İnşa Etme Rehberi

**Türkçe** · [English](REVERSE_ENGINEERING_GUIDE.en.md) · [Ana Sayfa (README)](../README.md)

Bu rehber, üretici mobil uygulamasına kilitli çalışan bir Bluetooth Low Energy (BLE) adreslenebilir RGB LED şeridinin (`Zengge` / `JACK V0.1`, Product ID `0x004C`) haberleşme protokolünü **hiçbir ikili dosyayı kırmadan veya tersine derlemeden** yalnızca standart BLE gözlemiyle nasıl çözdüğümüzü, paketleri nasıl yakaladığımızı ve yakalanan ham baytları nasıl gerçek zamanlı fizik motoru, 1D LED oyunları ve native macOS/iOS uygulamasına (**Yaldır**) dönüştürdüğümüzü adım adım anlatır.

> **Etik ve Kapsam Notu:** Bu çalışmadaki tüm testler, yazarın kendi sahip olduğu fiziksel LED şeridi ve standart işletim sistemi BLE/günlük arayüzleri kullanılarak yapılmıştır. Üretici uygulamasına ait hiçbir dosya veya kaynak bu depoda yer almaz.

---

## İçindekiler

1. [Ne Yapmak İstedik?](#1-ne-yapmak-istedik)
2. [Adım 1 — Cihazı Takma ve BLE Yayınını Keşfetme](#2-adım-1--cihazı-takma-ve-ble-yayınını-keşfetme)
3. [Adım 2 — GATT Servisleri, Karakteristikler ve MTU Tuzağı](#3-adım-2--gatt-servisleri-karakteristikler-ve-mtu-tuzağı)
4. [Adım 3 — Eski Zengge Komutları Neden Çalışmadı?](#4-adım-3--eski-zengge-komutları-neden-çalışmadı)
5. [Adım 4 — Gerçek Paketleri Nasıl Yakaladık?](#5-adım-4--gerçek-paketleri-nasıl-yakaladık)
6. [Adım 5 — Ham Baytları Çözümleme (Bit Seviyesinde Analiz)](#6-adım-5--ham-baytları-çözümleme-bit-seviyesinde-analiz)
7. [Adım 6 — Üretici Uygulaması Kapalıyken Canlı Doğrulama](#7-adım-6--üretici-uygulaması-kapalıyken-canlı-doğrulama)
8. [Adım 7 — Paketleri Nasıl Kullandık? (BLE V-Sync, Fizik, Oyunlar ve Uygulama Mimarisi)](#8-adım-7--paketleri-nasıl-kullandık-ble-v-sync-fizik-oyunlar-ve-uygulama-mimarisi)

---

## 1. Ne Yapmak İstedik?

### Problem
Piyasadaki pek çok uygun fiyatlı adreslenebilir RGB LED şerit (Zengge / SurpLife / Magic Home ekosistemi), yalnızca üreticinin mobil uygulamasıyla çalışacak şekilde satılır. Bu durum pratikte şu kısıtları getirir:
- Masaüstünde (macOS) yalnızca ağır bir iPad/Flutter mobil sarmalayıcısı çalışır.
- Klavye kısayolu, Menü Çubuğu, yerel REST API, Pomodoro, Mac CPU/Pil telemetrisi veya özel oyun/fizik efektleri eklenemez.
- Protokol belgelenmediği için şeride doğrudan Bluetooth komutu gönderilemez.

### Hedef
1. Fiziksel LED kontrolcüsünün BLE reklam paketini ve GATT yapısını tanımak.
2. Renk, parlaklık, güç, animasyon ve mikrofon komutlarının **gerçek bayt formatını** yakalayıp doğrulamak.
3. Üretici uygulamasını tamamen aradan çıkararak doğrudan Apple `CoreBluetooth` ile konuşan, sıfır bağımlılıklı, ultra hafif native **macOS** ve **iOS** uygulamaları (**Yaldır**) inşa etmek.

```mermaid
flowchart LR
    A["1. Cihazı Tak & BLE Tara"] --> B["2. GATT & MTU Keşfet"]
    B --> C["3. Gerçek TX/RX Paket Yakala"]
    C --> D["4. Çerçeve & HSV Baytlarını Çöz"]
    D --> E["5. Bağımsız Swift ile Canlı Doğrula"]
    E --> F["6. BLE V-Sync Motoru & Yaldır (macOS + iOS)"]
```

---

## 2. Adım 1 — Cihazı Takma ve BLE Yayınını Keşfetme

### Kritik Ön Koşul: Tek Bağlantı Kilidi
LED şeridini prize taktığınızda Bluetooth kontrolcüsü reklam (advertising) yayınına başlar. Ancak bu kontrolcüler aynı anda **yalnızca tek bir BLE central bağlantısı** kabul eder:
- Telefonunuzda veya Mac'te üretici uygulama (veya başka bir BLE istemcisi) bağlıysa cihaz reklam yayını yapmayı durdurur ve taramada görünmez.
- Bu nedenle keşif aşamasında üretici uygulamasının tamamen kapalı olduğundan emin olduk.

### Minimal CoreBluetooth Tarayıcı ile Cihazı Bulma
macOS'ta ek bir araç kurmadan doğrudan `swift` ile çevredeki BLE reklam paketlerini, Manufacturer Data ve Service Data baytlarını dökebiliriz:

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

### Yakalanan Gerçek Tarama Çıktısı
LED kontrolcüsüne güç verildiğinde yakalanan birebir satır şuydu:

```text
DEV | EB4C920D-F7BE-C254-3042-DDF40383FB8C | name=JACK V0.1:1046D8C8AC80 | rssi=-42
    | mfg=005a6123706650f0000050000000006400000001000000000000000100
    | svcData=["5A00": "610780acc8d84610004c1c030000"]
```

Burada iki dev ipucu yakaladık:
1. Üretici kimliği (`mfg` ilk 2 bayt `00 5a` ve Service Data anahtarı `5A00`), cihazın **Zengge** ailesine ait olduğunu kanıtladı.
2. `0x5A00` altındaki 14 byte'lık servis verisi cihazın tam kimlik kartıydı:

| Bayt İndeksi | Ham Hex | Çözümlenen Değer | Anlamı |
| --- | --- | --- | --- |
| `0` | `61` | `0x61` | Cihaz durum/tip bayrağı |
| `1` | `07` | `7` | **BLE Protokol Sürümü (v7)** |
| `2..7` | `80 ac c8 d8 46 10` | `10:46:D8:C8:AC:80` | Cihaz MAC adresi (ters bayt sırası; isimdeki `1046D8C8AC80` ile birebir eşleşir) |
| `8..9` | `00 4c` | `0x004C` (`76`) | **Product ID** (`AK001-ZJ21511` adreslenebilir şerit) |
| `10` | `1c` | `28` | Firmware sürümü |
| `11` | `03` | `3` | **LED Protokol Sürümü (v3)** |
| `12..13` | `00 00` | `0x0000` | Ek bayraklar |

Bu çözümleme daha sonra doğrudan [`ZenggeProtocol.parseServiceData(_:)`](../Sources/Yaldir/Models/ZenggeProtocol.swift) fonksiyonuna dönüştü.

---

## 3. Adım 2 — GATT Servisleri, Karakteristikler ve MTU Tuzağı

Cihaza `centralManager.connect(peripheral)` ile bağlanıp servis ve karakteristikleri listelediğimizde karşımıza çok sade bir GATT yapısı çıktı:

| Öğe | UUID | Özellikler | Görev |
| --- | --- | --- | --- |
| Ana Servis | `0xFFFF` | Primary Service | Zengge haberleşme servisi |
| Yazma Karakteristiği | `0xFF01` | `WriteWithoutResponse` | Mac/iPhone'dan şeride komut gönderme (`TX`) |
| Bildirim Karakteristiği | `0xFF02` | `Notify` (CCCD `0x2902`) | Şeritten durum ve onay alma (`RX`) |

### Kritik Tuzak: ATT MTU Anlaşma Süresi
CoreBluetooth cihaza bağlandığı anda `peripheral.maximumWriteValueLength(for: .withoutResponse)` değeri ilk birkaç yüz milisaniye boyunca varsayılan BLE 4.0 limiti olan **`20 byte`** görünür. Ancak yaklaşık `~400–450 ms` içinde işletim sistemi ile kontrolcü arasında ATT MTU anlaşması tamamlanır ve limit **`182 byte`** seviyesine çıkar.

- `20 byte` iken büyük paket göndermeye çalışırsanız paket bölünür veya cihaz tarafından reddedilir.
- Çözüm: `0xFF02` bildirimini açtıktan sonra `0.45 sn` bekleyip gerçek `negotiatedMTU` (`182`) okunduktan sonra ilk durum sorgusu (`EA 81`) gönderilir (bkz. [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift)).

### İlk Canlı El Sıkışma (`EA 81`)
`0xFF01`'e transport çerçeveli `EA 81` (`cmdId = 0x0A`) sorgusunu gönderdiğimizde `0xFF02`'den anında 27 byte'lık gerçek cihaz yanıtı geldi:

```text
RX <- 04 03 80 00 00 1b 1c 15 ea 81 02 00 4c 03 23 70 66 50 f0 00 00 50 00 00 00 00 64 00 00 00 01 00 00 00 00
```

Bu paketteki `00 4c` (Product ID 76), `23` (Güç Açık), `00 64` (100 adet adreslenebilir LED) değerleri, cihazla doğru kanaldan konuştuğumuzu kesinleştirdi.

---

## 4. Adım 3 — Eski Zengge Komutları Neden Çalışmadı?

Açık kaynak Zengge / LEDnetWF / Magic Home depolarında belgelenmiş eski komutları (`3B ...`, `E1 01`, `E1 03`) test ettiğimizde çok ilginç bir davranışla karşılaştık:
- Kontrolcü paketi alıyor ve `0xFF02` üzerinden `16 EA 81` durum bildirimi dönüyordu.
- **Fakat fiziksel LED şeridinde hiçbir renk veya animasyon değişmiyordu!**

Bunun nedeni cihazın `Product ID = 0x004C` ve `LED v3` olmasıydı: bu donanım revizyonu eski `E1 01` / `E1 03` (4 bayt `A1 H S V`) komutlarını yoksayıyor, yerine belgelenmemiş yeni nesil **`E5`** komut ailesini bekliyordu.

Tahmin yürütmek yerine üretici uygulamasının aynı şeride tam olarak hangi baytları gönderdiğini doğrudan gözlemlemeye geçtik.

---

## 5. Adım 4 — Gerçek Paketleri Nasıl Yakaladık?

### Kullandığımız Temiz Yöntem: Uygulama Çalışma Zamanı Günlüğü (`open --stderr`)
Apple Silicon Mac üzerinde çalışan üretici uygulaması (`ZENGGE.app`), kendi BLE sürücü katmanındaki her `write` (TX) ve `onNotifyRead` (RX) olayını standart hata çıktısına (`stderr`) ham hex olarak logluyordu.

Hiçbir binary yamalaması veya hata ayıklayıcı (debugger) bağlamadan, yalnızca standart macOS `open` komutuyla stderr çıktısını bir metin dosyasına yönlendirdik:

```bash
rm -f /tmp/zengge_stderr.log
open -n -a ZENGGE.app --stderr /tmp/zengge_stderr.log
```

Ardından uygulamada her seferinde **tek bir değişkeni değiştiren** kontrollü test adımları uyguladık (aralarda ~1 saniye bekleyerek logdaki zaman damgalarını net ayırdık):
1. Güç düğmesi: **Kapat** -> **Aç**
2. Sabit renk: **Kırmızı** -> **Yeşil** -> **Mavi** -> **Sarı/Beyaz**
3. Parlaklık kaydırıcısı: **%50** -> **%100**
4. Sahne / Animasyon sekmesinden hazır bir animasyon seçme
5. Dahili mikrofon müzik modunu açıp kapatma

### Yakalanan Gerçek Log Çıktısından Birebir Kesit
Log dosyasını açtığımızda aradığımız tüm cevaplar tüm çıplaklığıyla karşımızdaydı:

```text
2026-12-29 00:00:15.343 ... ble bleVersion: 7
2026-12-29 00:00:15.343 ... ble mtu: 182
2026-12-29 00:00:15.343 ... ble命令 writeVersion: 0
2026-12-29 00:00:15.343 ... ble命令 长度: 75
2026-12-29 00:00:15.343 ... write: device==>80ACC8D84610 cmdId==>11
                            payload==>{length = 67, bytes = 0xe5030000 00001422 44642244 64224464 ...}
2026-12-29 00:00:15.403 ... ble命令 update data :
                            04af8000001b1c16ea8102004c0323a30250f000006400000000640000000100000000
```

> **Kendi Başka Bir BLE Cihazınız İçin Alternatif Yakalama Yolları:** Eğer incelediğiniz başka bir cihazın uygulaması log yazmıyorsa iki standart yöntem kullanılır:
> 1. **macOS PacketLogger** (Apple *Additional Tools for Xcode* paketi): Doğrudan çekirdek düzeyinde tüm BLE HCI/ATT trafiğini yakalar.
> 2. **Android Bluetooth HCI Snoop Log**: Geliştirici Seçenekleri'nden açılır, `adb bugreport` ile `btsnoop_hci.log` çekilir ve Wireshark'ta `btatt.opcode == 0x52 || btatt.opcode == 0x1b` filtresiyle tüm yazma/bildirim paketleri incelenir.

---

## 6. Adım 5 — Ham Baytları Çözümleme (Bit Seviyesinde Analiz)

Yakalanan ham baytları üç katmana ayırarak tamamen çözdük:

### Katman 1: Zengge Transport v0 Çerçeveleme
Logdaki şu iki sayı çerçeve başlığını hemen ele verdi:
- `payload` uzunluğu = **`67 byte`**
- Toplam BLE yazma uzunluğu (`长度`) = **`75 byte`**
- Fark = **`8 byte` Transport v0 başlığı** (`writeVersion: 0`, `cmdId = 11 = 0x0B`).

#### Tek Paket (`payload.count + 8 <= MTU`)
```text
Bayt:  [ 0 ] [ 1 ] [ 2 ] [ 3 ] [   4   ] [   5   ] [    6    ] [   7   ] [ 8 ... ]
Değer:  0x00   seq  0x80  0x00   len_hi    len_lo    len + 1     cmdId    payload
```
67 byte'lık `E5 03` paketi için:
- `totalLen` = `67` = `0x00 0x43`
- `chunkLen + 1` = `68` = `0x44`
- `cmdId` = `0x0B`
- Başlık: `00 <seq> 80 00 00 43 44 0B` (8 byte) + 67 byte payload = **75 byte**.

#### Parçalı Paket (`payload.count + 8 > MTU`)
100 piksellik bir donanım animasyonu (`E5 02`) tam **`309 byte`** payload üretir (`309 + 8 = 317 > 182`). Bu durumda `0x40` (segmented) bayrağı açılır ve paket `182 B` + `140 B` olarak iki parçada (~12 ms arayla) gönderilir:

```text
İlk parça:  40 <seq> 00 00 <total_hi> <total_lo> <chunk+1> <cmdId> <payload[0 .. MTU-8]>
Ara parça:  40 <seq> <idx_hi>        <idx_lo>    <chunk>   <payload...>
Son parça:  40 <seq> <idx_hi | 0x80> <idx_lo>    <chunk>   <payload...>
```

### Katman 2: Kompakt 3-Byte HSV Paketleme (`22 44 64` Gizemi)
Sabit renk komutunun `E5 03 00 00 00 00 14` (`0x14 = 20` bölge) başlığından sonra 20 kez tekrar eden 3 byte'lık blok `22 44 64` idi:
- 3. bayt `0x64` = **`100`** (Parlaklık `V`, 0–100 arası; parlaklığı %50'ye indirdiğimizde `0x32` oldu!).
- İlk 2 bayt `0x2244` = `8772` (`0010 0010 0100 0100` ikilik):
  - Hue (`0..360`) 9 bit gerektirir (`2^9 = 512`), Saturation (`0..100`) 7 bit gerektirir (`2^7 = 128`). Toplam: **`9 + 7 = 16 bit = 2 byte`**!
  - Üst 9 bit: `8772 >> 7 = 68` -> **Hue = 68°**
  - Alt 7 bit: `8772 & 0x7F = 68` -> **Saturation = %68**

Paketleme formülü doğrulandı:
```swift
let packed = (hue << 7) | sat         // hue: 0..360, sat: 0..100
let hsHi   = UInt8((packed >> 8) & 0xFF)
let hsLo   = UInt8(packed & 0xFF)
let val    = UInt8(brightness)        // 0..100
```

Hızlı kontrol tablosu:

| Renk | Hue | Sat | Val | `(hue << 7) \| sat` | 3-Byte Hex |
| --- | --- | --- | --- | --- | --- |
| Kırmızı | `0°` | `100%` | `100%` | `0x0064` | `00 64 64` |
| Yeşil | `120°` | `100%` | `100%` | `0x3C64` | `3C 64 64` |
| Turkuaz | `180°` | `100%` | `100%` | `0x5A64` | `5A 64 64` |
| Mavi | `240°` | `100%` | `100%` | `0x7864` | `78 64 64` |
| Kapalı Piksel | `0°` | `0%` | `0%` | `0x0000` | `00 00 00` |

### Katman 3: Tüm Doğrulanmış Komutlar

| Komut | `cmdId` | Payload Yapısı | Toplam Boyut | Önemli Detay |
| --- | --- | --- | --- | --- |
| **Güç Aç / Kapat** | `0x0B` | `E0 01 00 23` (Aç) / `E0 01 00 24` (Kapat) + `10 x 0x00` | 14 B (çerçeveli 22 B) | Tek pakette anında tepki |
| **Sabit / 20 Bölge** | `0x0B` | `E5 03 00 00 00 00 14` + `20 x (hs_hi hs_lo V)` | 67 B (çerçeveli 75 B) | Her bölge ayrı renk/parlaklık alabilir; tek BLE paketine sığar |
| **Donanım Animasyonu** | `0x0B` | `E5 02 00 <bri> <mode 1..12> <dir 1..6> <spd> 00 <N>` + `N x (hs_hi hs_lo V)` | `9 + 3N` B (100 LED = 309 B) | `dir=01` ileri, `02` geri, `03` merkezden, **`05` = 60 FPS donanım Bounce** |
| **Dahili Mic Müzik** | `0x0A` | `E1 05 <on> <bri> <mode> 00 <dir> <sens> [17x00] A1 00 00 00 06 [6x A1 hs_hi hs_lo V]` | 54 B | Kapatırken hemen `E5 03` gönderilmezse şerit sessiz `0x62` modunda karanlık kalır |
| **Durum Sorgusu** | `0x0A` | `EA 81` | 2 B | `0xFF02`'den 27 B `15/16 EA 81` durum paketi döndürür |

#### `EA 81` Durum Bildirimi Bayt Haritası (27 Byte)
```text
Bayt:  0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 ...
Örnek: ea 81 02 00 4c 03 23 a3 06 3c f0 00 00 64 00 00 00 00 64 ...
       └──┘  │  └──┘  │  │  │  │  │           │           └──┘
       Başlık│   PID  │  │  │  │  └─ Hız      └─ Parlaklık └─ LED Sayısı (0x0064 = 100)
             │(0x004C)│  │  │  └─ Alt Mod
             └─ Ver   │  │  └─ Mod (`0xA3` E5-03, `0x70` E5-02, `0x62` Mic)
                      │  └─ Güç (`0x23` Açık, `0x24` Kapalı)
                      └─ LED Protokol Sürümü (`0x03`)
```

---

## 7. Adım 6 — Üretici Uygulaması Kapalıyken Canlı Doğrulama

Teoriyi kanıtlamak için `ZENGGE.app` sürecini tamamen kapattık ve yalnızca yukarıdaki formülleri içeren bağımsız bir Swift `CoreBluetooth` test betiğiyle şeride sırayla şu komutları yolladık:
1. `E5 03` Tam Kırmızı (75 B tek paket)
2. `E5 03` Tam Turkuaz (75 B tek paket)
3. `E5 03` 20 Bölgeli Gökkuşağı (75 B tek paket)
4. `E5 02` 100 Piksellik Akış Animasyonu (`[182 B, 140 B]` parçalı paket)
5. `E0 01` Güç Kapat -> Güç Aç

Gerçek terminal çıktısı:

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

Fiziksel şerit her pakette anında renk değiştirdi, aktı, kapandı ve açıldı. Üretici uygulamasına olan bağımlılık tamamen bitti.

---

## 8. Adım 7 — Paketleri Nasıl Kullandık? (BLE V-Sync, Fizik, Oyunlar ve Uygulama Mimarisi)

Protokolü çözdükten sonra elimizde iki güçlü yetenek vardı:
1. **Donanım motoru (`E5 02`)**: Kontrolcünün kendi işlemcisinde **60 FPS** çalışan 100 piksellik sahneler ve yerel Bounce (`dir=05`).
2. **20x1 Canlı Framebuffer (`E5 03`)**: Her biri yalnızca `75 byte` olan (parçalama gerektirmeyen) 20 bağımsız ışık bölgesi! Yani odadaki LED şeridi, Mac ve iPhone tarafından gerçek zamanlı sürülebilen **20 piksellik fiziksel bir ekran** gibi kullanılabilirdi.

### Mühendislik Engeli: Canlı Efekt & Oyunlarda Gecikme Neden Oluştu?
İlk canlı efekt ve oyun denemesinde sabit `30–70 ms` aralıklı bir zamanlayıcıyla `E5 03` akıttığımızda gözle görülür donma ve gecikme oluştu. Kontrolcüye doğrudan bir gecikme testi (benchmark) koşturduk ve gerçek darboğazı milisaniye bazında ölçtük:

| Test Yöntemi | Gönderilen Kare | Kontrolcü Onayı (`16 EA 81`) | Paket Kaybı | Ortalama RTT | Sonuç |
| --- | --- | --- | --- | --- | --- |
| **Kör Zamanlayıcı (`30 ms`)** | 20 kare (`596 ms`) | 8 / 20 | **%60 kayıp** | Kuyruk şişmesi | Bufferbloat, tuş gecikmesi, takılma |
| **Kapalı Döngü BLE V-Sync** | 20 kare (`1.67 sn`) | **20 / 20** | **%0 kayıp** | **83.4 ms** (`63–90 ms`, ~12–16 FPS) | Sıfır kuyruk, anlık tepki |

### Çözüm: Kapalı Döngü BLE V-Sync Mimarisi
Kontrolcü her `E5 03` karesini işleyip şeride bastıktan hemen sonra `0xFF02` üzerinden `16 EA 81` bildirimini geri itiyordu. Bu bildirimi bir **donanım V-Sync sinyali** olarak kullandık:

```mermaid
sequenceDiagram
    participant Engine as Fizik / Oyun Motoru (dt)
    participant BLE as BLEManager (75B Zero-Alloc)
    participant LED as JACK V0.1 (0x004C)

    Engine->>BLE: 1. Kareyi hesapla (gerçek dt)
    BLE->>LED: TX 0xFF01: E5 03 (75 B, tek paket)
    Note over BLE: isLiveFrameInFlight = true (160ms watchdog)
    LED-->>BLE: RX 0xFF02: 16 EA 81 (işlendi, ~63-85ms)
    BLE->>Engine: onLiveFrameAcknowledged()
    Engine->>BLE: 2. Bir sonraki kareyi anında gönder
```

Buna ek olarak yüksek akıcılık ve minimum kaynak tüketimi için dört optimizasyon daha uyguladık:
1. **Sıfır Ara Bellek Ayırması (`encodeLiveSegmentsPacket`)**: Her karede ara dizi oluşturmak yerine 8 byte Transport v0 başlığı + 7 byte `E5 03` başlığı + 60 byte paketlenmiş HSV doğrudan 75 byte'lık tek bir `Data` tamponuna (`withUnsafeMutableBytes`) yazılır.
2. **Gerçek Zamanlı `dt` Fiziği & 160 ms Giriş Tamponu**: BLE gecikmesi 60 ms de olsa 90 ms de olsa toplar ve parçacıklar `CACurrentMediaTime()` farkına göre doğru hızda hareket eder; oyunlarda basılan tuşlar `160 ms` tamponlanarak kare arasına denk gelen vuruşlar kaçmaz.
3. **Arayüz Yeniden Çizim İzolasyonu**: Akış sırasında her `16 EA 81` yanıtında ana SwiftUI görünümünün tamamını yeniden çizdirmek yerine yalnızca tek geçişli `Canvas` şerit önizlemesi güncellenir; statik arka planlarda ağır `blur` kaldırılıp hafif `RadialGradient` kullanılır (boşta **%0.0 CPU**, native ikili dosya **1.2 MB**).
4. **Tek Sahiplik Kilidi (`claimExclusiveControl`)**: Sabit Renk, Şerit Boyama, Canlı Fizik, Oyun, Akıllı Mod, Müzik veya Odak Zamanlayıcıdan biri başladığında diğer tüm aktif akış döngüleri otomatik ve temiz biçimde durur; komutlar asla çakışmaz.

### Kod Haritası: Protokol Baytlarından Özelliklere

| Katman | Dosya | Ne Yapar? |
| --- | --- | --- |
| **Protokol & Paketleyici** | [`ZenggeProtocol.swift`](../Sources/Yaldir/Models/ZenggeProtocol.swift) | `5A00` servis verisi, `packHS`, `E0 01`, `E5 02`, `E5 03`, `E1 05`, `EA 81`, v0 parçalama ve zero-alloc 75B akış paketleyici |
| **BLE & V-Sync Yöneticisi** | [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift) | Otomatik tarama/bağlantı, MTU anlaşma beklemesi, slider throttle, kapalı döngü ACK pacing + 160ms watchdog |
| **Canlı Fizik Motoru** | [`LiveEffectsEngine.swift`](../Sources/Yaldir/Engine/LiveEffectsEngine.swift) | `E5 03` üzerinde 9 gerçek zamanlı fizik/shader efekti (Bounce, Yerçekimi, Çarpışma, Şömine, Matrix, Plazma, Kalp Atışı, Şimşek, Çakar) |
| **1D LED Oyun Motoru** | [`LEDGameEngine.swift`](../Sources/Yaldir/Engine/LEDGameEngine.swift) | Fiziksel şerit üzerinde LED Pong (1P/2P), Refleks Avcısı, Halat Çekme ve Simon Renk Hafızası |
| **Akıllı Modlar & Ses** | [`SmartModesEngine.swift`](../Sources/Yaldir/Engine/SmartModesEngine.swift), [`MacAudioReactiveEngine.swift`](../Sources/Yaldir/Engine/MacAudioReactiveEngine.swift) | CPU/Pil barı, 20-LED saat, 4-7-8 nefes, sirkadiyen ışık, Mors feneri ve `AVAudioEngine` canlı mikrofon spektrumu |
| **Odak & Otomasyon** | [`FocusTimerEngine.swift`](../Sources/Yaldir/Engine/FocusTimerEngine.swift), [`LocalAPIServer.swift`](../Sources/Yaldir/Server/LocalAPIServer.swift) | Pomodoro ışık çubuğu, Uyku Sönümü, Gün Doğumu ve `127.0.0.1:55770` yerel REST API |
| **iPhone Eşlikçi & Sensör** | [`iOS/IOSMotionEngine.swift`](../iOS/IOSMotionEngine.swift), [`iOS/`](../iOS/) | Aynı çekirdek üzerine `CoreMotion` jiroskop eğim topu, hedef yakalama, salla-değiştir ve Taptic haptik |

---

## İleri Okuma & Kaynaklar

- Türkçe Ana Dokümantasyon: [README.md](../README.md)
- İngilizce Rehber: [REVERSE_ENGINEERING_GUIDE.en.md](REVERSE_ENGINEERING_GUIDE.en.md)
- Hazır Universal macOS Sürümü: [v1.0.0 Releases](https://github.com/atakanargn/yaldir-led-controller/releases/tag/v1.0.0)

# Zengge BLE LED Protokolü Reverse Engineering ve Yaldır Geliştirme Rehberi

[Web sürümü](https://atakanargn.github.io/yaldir-led-controller/rehber.html) · **Türkçe** · [English](REVERSE_ENGINEERING_GUIDE.en.md) · [Genel BLE Çözümleme Rehberi](BLE_SNIFFING_PLAYBOOK.md) · [Ana Sayfa (README)](../README.md)

Bu rehber, üretici mobil uygulamasına kilitli çalışan bir Bluetooth Low Energy (BLE) adreslenebilir RGB LED şeridinin (`Zengge` / `JACK V0.1`, Product ID `0x004C`) haberleşme protokolünü **herhangi bir binary'yi decrypt veya disassemble etmeden** yalnızca standart BLE gözlemiyle nasıl çözdüğümüzü, raw packet'leri nasıl yakaladığımızı ve bu byte'ları nasıl gerçek zamanlı physics engine, 1D LED oyunları ve native macOS/iOS uygulamasına (**Yaldır**) dönüştürdüğümüzü adım adım anlatır.

> **Etik ve Kapsam Notu:** Bu çalışmadaki tüm testler, yazarın kendi sahip olduğu fiziksel LED şeridi ve standart OS Bluetooth/logging araçları kullanılarak yapılmıştır. Üretici uygulamasına ait hiçbir binary veya asset bu repoda yer almaz.

---

## İçindekiler

1. [Ne Yapmak İstedik?](#1-ne-yapmak-istedik)
2. [Adım 1 — Cihazı Takma ve BLE Advertising Keşfi](#2-adım-1--cihazı-takma-ve-ble-advertising-keşfi)
3. [Adım 2 — GATT Service, Characteristic ve MTU Negotiation Tuzağı](#3-adım-2--gatt-service-characteristic-ve-mtu-negotiation-tuzağı)
4. [Adım 3 — Legacy Zengge Komutları Neden Çalışmadı?](#4-adım-3--legacy-zengge-komutları-neden-çalışmadı)
5. [Adım 4 — Gerçek Paketleri Nasıl Yakaladık?](#5-adım-4--gerçek-paketleri-nasıl-yakaladık)
6. [Adım 5 — Raw Byte Analizi (Bit-Level Decoding)](#6-adım-5--raw-byte-analizi-bit-level-decoding)
7. [Adım 6 — Vendor App Kapalıyken Standalone Live Doğrulama](#7-adım-6--vendor-app-kapalıyken-standalone-live-doğrulama)
8. [Adım 7 — Paketleri Nasıl Kullandık? (BLE V-Sync, Physics, Arcade ve Mimari)](#8-adım-7--paketleri-nasıl-kullandık-ble-v-sync-physics-arcade-ve-mimari)

---

## 1. Ne Yapmak İstedik?

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **BLE (Bluetooth Low Energy)** | Düşük enerjili Bluetooth standardı; akıllı LED, saat ve sensörler bu katmanla haberleşir. |
| **Reverse Engineering** | Tersine mühendislik; bir sistemin belgelenmemiş çalışma biçimini ve protokolünü gözlemleyerek çözme süreci. |
| **Binary / Decrypt / Disassemble** | Derlenmiş makine kodu dosyası / şifresini çözme / makine kodunu assembly'ye çevirme (bu projede **yapılmadı**). |
| **Vendor App** | Cihazı üreten firmanın kendi resmi mobil uygulaması (burada `ZENGGE.app`). |
| **Mobile Wrapper** | Mobil arayüzü masaüstünde çalıştıran ağır kapsayıcı katman. |
| **Payload** | Bir veri paketinin başlık (header) dışındaki asıl anlamlı veri yükü. |
| **GATT (Generic Attribute Profile)** | BLE cihazlarının servis ve veri kanallarını tanımlayan standart veri yapısı. |
| **Native / Zero-Dependency** | Doğrudan işletim sisteminin kendi dili ve API'leriyle yazılmış, harici kütüphane gerektirmeyen yazılım. |
| **Localhost REST API** | Sadece kendi bilgisayarından (`127.0.0.1`) erişilen yerel HTTP otomasyon arayüzü. |

</details>

### Problem
Piyasadaki pek çok uygun fiyatlı adreslenebilir RGB LED şerit (Zengge / SurpLife / Magic Home ekosistemi), yalnızca üreticinin mobil uygulamasıyla çalışacak şekilde kilitlidir:
- macOS'ta yalnızca ağır bir iPad/Flutter mobile wrapper çalışır.
- Klavye kısayolu, Menu Bar hızlı kontrolü, localhost REST API, Pomodoro barı, Mac CPU/battery telemetrisi veya özel 1D LED oyun/efektleri eklenemez.
- Yeni nesil `Product ID 0x004C` cihazların kullandığı komut ailesi açık kaynak dokümanlarda yer almadığı için doğrudan BLE komutu gönderilemez.

### Hedef (Asıl Amaç: BLE Protokol Çözümlemeyi Öğrenmek)
Bu projenin temel motivasyonu yalnızca yeni bir LED uygulaması yapmak değil; **belgelenmemiş bir BLE cihazının gelen/giden paketlerini yakalama, bit seviyesinde çözümleme ve sıfırdan kendi bağımsız kontrolcüsünü geliştirme sürecini uygulamalı olarak öğrenmektir**:
1. Fiziksel LED controller'ın BLE advertising payload'ını ve GATT yapısını çıkarmak.
2. Power, solid color, per-segment color, hardware animation ve hardware mic komutlarının **exact wire byte** yapısını yakalayıp doğrulamak.
3. Vendor app'i tamamen aradan çıkarıp doğrudan Apple `CoreBluetooth` üzerinde çalışan, zero-dependency, ultra hafif native **macOS** ve **iOS** uygulamalarını (**Yaldır**) bu öğrenmenin somut çıktısı olarak inşa etmek.

```mermaid
flowchart LR
    A["1. Cihazı Tak & BLE Scan"] --> B["2. GATT & MTU Keşfet"]
    B --> C["3. Gerçek TX/RX Packet Yakala"]
    C --> D["4. Framing & HSV Byte Çöz"]
    D --> E["5. Standalone Swift ile Doğrula"]
    E --> F["6. BLE V-Sync Engine & Yaldır (macOS + iOS)"]
```

---

## 2. Adım 1 — Cihazı Takma ve BLE Advertising Keşfi

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Advertising** | Reklam yayını; bağlanılmamış BLE cihazının etrafa kimliğini ("ben buradayım") belirli aralıklarla duyurması. |
| **Central / Peripheral** | Yöneten taraf (macOS/iOS cihaz = Central) ve yönetilen çevre birimi (LED kontrolcüsü = Peripheral). |
| **Single-Central Lock** | Tek bağlantı kilidi; aynı anda yalnızca 1 cihaz bağlanabilir, ikinci cihaz taramada kontrolcüyü göremez. |
| **Scan / Dump** | Çevredeki BLE cihazlarını tarama / ham veriyi ekrana veya dosyaya dökme. |
| **RSSI** | Alınan sinyal gücü göstergesi (dBm cinsinden; `-42` çok yakın, `-85` uzak). |
| **Manufacturer Data / Service Data** | Üreticinin advertising paketi içine gömdüğü özel kimlik ve durum byte'ları (`0x005A` / `0x5A00`). |
| **Byte Offset** | Bir veri dizisinde belirli bir byte'ın `0`'dan başlayan sıra konumu. |
| **Reverse Byte Order (Little-Endian)** | Çok byte'lı verinin bellekte veya pakette sondan başa doğru dizilmesi. |
| **Firmware / Parser** | Donanım içi gömülü yazılım / ham byte dizisini anlamlı alanlara ayıran çözücü kod. |

</details>

### Kritik Ön Koşul: Single-Central BLE Kilidi
LED şeridine güç verdiğinizde Bluetooth controller advertising yayınına başlar. Ancak bu controller'lar aynı anda **yalnızca tek bir BLE central** bağlantısı kabul eder:
- Mobil cihazınızda veya Mac'te vendor app (veya başka bir BLE client) bağlıysa cihaz advertising yapmayı keser ve scan sonuçlarında görünmez.
- Bu yüzden keşif öncesinde vendor app'i tamamen kapattık.

### Minimal CoreBluetooth Scanner ile Cihazı Bulma
macOS'ta ek bir araç kurmadan doğrudan `swift` ile çevredeki BLE advertising paketlerini, Manufacturer Data ve Service Data byte'larını dump edebiliriz:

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

### Yakalanan Gerçek Scan Çıktısı
Controller'a güç verildiğinde yakalanan birebir çıktı:

```text
DEV | 01234567-89AB-CDEF-0123-456789ABCDEF | name=JACK V0.1:AABBCCDDEEFF | rssi=-42
    | mfg=005a6123706650f0000050000000006400000001000000000000000100
    | svcData=["5A00": "6107ffeeddccbbaa004c1c030000"]
```

Buradan iki kritik bilgi çıktı:
1. Manufacturer ID (`mfg` ilk 2 byte `00 5a` ve Service Data UUID `5A00`), cihazın **Zengge** ailesine ait olduğunu netleştirdi.
2. `0x5A00` altındaki 14-byte Service Data cihazın tam donanım kimliğini veriyordu:

| Byte Offset | Raw Hex | Decoded Değer | Anlamı |
| --- | --- | --- | --- |
| `0` | `61` | `0x61` | Status / device flag |
| `1` | `07` | `7` | **BLE Protocol Version (v7)** |
| `2..7` | `ff ee dd cc bb aa` | `AA:BB:CC:DD:EE:FF` | MAC adresi (reverse byte order; advertising name'deki `AABBCCDDEEFF` ile eşleşir) |
| `8..9` | `00 4c` | `0x004C` (`76`) | **Product ID** (`AK001-ZJ21511` adreslenebilir şerit) |
| `10` | `1c` | `28` | Firmware version |
| `11` | `03` | `3` | **LED Protocol Version (v3)** |
| `12..13` | `00 00` | `0x0000` | Ek flag'ler |

Bu parser doğrudan [`ZenggeProtocol.parseServiceData(_:)`](../Sources/Yaldir/Models/ZenggeProtocol.swift) fonksiyonunda kullanıldı.

---

## 3. Adım 2 — GATT Service, Characteristic ve MTU Negotiation Tuzağı

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **GATT Service / Characteristic** | BLE içindeki klasör (Service) ve onun içindeki okuma/yazma uç noktası (Characteristic). |
| **UUID** | Servis ve karakteristikleri benzersiz tanımlayan 16-bit (`0xFF01`) veya 128-bit kimlik numarası. |
| **WriteWithoutResponse** | Karşı taraftan BLE katmanı onayı beklemeden hızlı veri yazma modu (canlı akış için kritik). |
| **Notify / CCCD (`0x2902`)** | Cihazın kendiliğinden durum bildirimi göndermesi / bu bildirimleri açan abonelik anahtarı. |
| **TX / RX** | Transmit (gönderilen veri, Host -> LED) ve Receive (alınan veri, LED -> Host). |
| **ATT MTU & MTU Negotiation** | Tek BLE paketinde taşınabilen maksimum byte boyutu (`20B` -> `182B`) ve bağlantı başında iki tarafın bu boyutta anlaşması. |
| **Handshake / State Query** | İlk el sıkışma / cihazın güncel güç, mod ve LED sayısını isteyen durum sorgusu (`EA 81`). |

</details>

Cihaza `centralManager.connect(peripheral)` ile bağlanıp GATT tablosunu taradığımızda oldukça temiz bir yapı çıktı:

| Tip | UUID | Properties | Görev |
| --- | --- | --- | --- |
| Primary Service | `0xFFFF` | Primary | Zengge kontrol servisi |
| Write Characteristic | `0xFF01` | `WriteWithoutResponse` | Host -> LED komut yazma (`TX`) |
| Notify Characteristic | `0xFF02` | `Notify` (CCCD `0x2902`) | LED -> Host state & ACK notification (`RX`) |

### Kritik Tuzak: ATT MTU Negotiation Süresi
CoreBluetooth cihaza bağlandığı anda `peripheral.maximumWriteValueLength(for: .withoutResponse)` değeri ilk birkaç yüz milisaniye boyunca BLE 4.0 default limiti olan **`20 byte`** döner. Yaklaşık `~400–450 ms` içinde OS ile controller arasında ATT MTU negotiation tamamlanır ve limit **`182 byte`** seviyesine çıkar.

- MTU `20 byte` iken 75-byte komut basmaya çalışırsanız paket sessizce kesilir veya drop olur.
- Çözüm: `0xFF02` notify açıldıktan sonra `0.45 s` bekleyip `negotiatedMTU` (`182`) okunduktan sonra ilk state query (`EA 81`) gönderilir (bkz. [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift)).

### İlk Live Handshake (`EA 81`)
`0xFF01`'e Transport v0 ile sarmalanmış `EA 81` (`cmdId = 0x0A`) sorgusu yazdığımızda `0xFF02`'den anında 27-byte state yanıtı döndü:

```text
RX <- 04 03 80 00 00 1b 1c 15 ea 81 02 00 4c 03 23 70 66 50 f0 00 00 50 00 00 00 00 64 00 00 00 01 00 00 00 00
```

İçindeki `00 4c` (Product ID 76), `23` (Power ON) ve `00 64` (100 LED) değerleri, cihazla doğru GATT kanalı üzerinden iki yönlü haberleştiğimizi kanıtladı.

---

## 4. Adım 3 — Legacy Zengge Komutları Neden Çalışmadı?

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Legacy** | Eski nesil; önceki donanım sürümlerinde çalışan ancak yeni seride terk edilen komut seti (`E1 01` / `E1 03`). |
| **Notification** | Cihazın `0xFF02` üzerinden geri yolladığı anlık durum paketi. |
| **Hardware Revision** | Aynı ürün ailesinin farklı işlemci veya firmware kullanan alt donanım sürümü (`Product ID 0x004C`, `LED v3`). |
| **Wire (Over-the-Wire)** | Bluetooth hattından fiilen gidip gelen gerçek paket verisi. |

</details>

Açık kaynak Zengge / LEDnetWF / Magic Home repolarında belgelenmiş legacy komutları (`3B ...`, `E1 01`, `E1 03`) denediğimizde beklenmedik bir durumla karşılaştık:
- Controller paketi alıyor ve `0xFF02` üzerinden `16 EA 81` notification'ı geri dönüyordu.
- **Ama fiziksel LED şeridinde renk veya animasyon hiç değişmiyordu.**

Sebebi cihazın `Product ID = 0x004C` (`LED v3`) olmasıydı: bu donanım revizyonu eski 4-byte `A1 H S V` formatlı `E1 01` / `E1 03` komutlarını yoksayıyor, yerine yeni nesil **`E5`** komut ailesini bekliyordu.

Byte tahmini yapmak yerine vendor app'in aynı cihaza wire üzerinden tam olarak ne yazdığını doğrudan gözlemlemeye geçtik.

---

## 5. Adım 4 — Gerçek Paketleri Nasıl Yakaladık?

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Runtime / `stderr`** | Çalışma zamanı / uygulamanın standart hata ve teşhis çıktısı kanalı. |
| **BLE Layer** | Uygulamanın Bluetooth paketlerini hazırlayıp gönderen alt sürücü katmanı. |
| **Raw Hex** | Ham onaltılık (0–9, A–F) byte gösterimi (örn. `e5 03 00 00`). |
| **Binary Patch / Debugger Attach** | Uygulama dosyasını değiştirme / hata ayıklayıcı bağlama (ikisi de **yapılmadı**). |
| **Timestamp** | Log satırının üretildiği milisaniye hassasiyetinde zaman damgası. |
| **PacketLogger / HCI Snoop Log** | macOS ve Android'de işletim sistemi düzeyinde tüm Bluetooth trafiğini kaydeden resmi teşhis araçları. |
| **Wireshark Display Filter** | Binlerce yakalanmış paket içinden sadece istenen BLE ATT komutlarını süzme kuralı. |

</details>

### Kullandığımız Yöntem: Runtime `stderr` Log Yakalama (`open --stderr`)
Apple Silicon Mac üzerinde çalışan vendor app (`ZENGGE.app`), kendi BLE layer'ındaki her `write` (`TX`) ve `onNotifyRead` (`RX`) olayını raw hex olarak doğrudan `stderr`'e yazıyordu.

Hiçbir binary patch veya debugger attach yapmadan, yalnızca standart macOS `open` komutuyla `stderr` çıktısını bir log dosyasına yönlendirdik:

```bash
rm -f /tmp/zengge_stderr.log
open -n -a ZENGGE.app --stderr /tmp/zengge_stderr.log
```

Sonrasında arayüzde her seferinde **tek bir parametreyi değiştiren** izole test aksiyonları yaptık (logdaki timestamp'lerin birbirine karışmaması için aralarda ~1 sn bekledik):
1. Power toggle: **OFF** -> **ON**
2. Solid color: **Kırmızı** -> **Yeşil** -> **Mavi** -> **Sarı/Beyaz**
3. Brightness slider: **%50** -> **%100**
4. Animation sekmesinden tek bir preset seçme
5. Hardware mic music modunu açıp kapatma

### Yakalanan Gerçek Log Çıktısından Kesit
Log dosyasını incelediğimizde aradığımız tüm wire verisi doğrudan karşımızdaydı:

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

> **Başka BLE Cihazlar İçin Alternatif Capture Yöntemleri:** Eğer incelediğiniz farklı bir uygulamanın `stderr` logu yoksa iki standart yöntem kullanılır (tüm detaylar için [Genel BLE Çözümleme Rehberi](BLE_SNIFFING_PLAYBOOK.md)):
> 1. **macOS PacketLogger** (Apple *Additional Tools for Xcode*): Kernel-level tüm BLE HCI/ATT trafiğini yakalar.
> 2. **Android Bluetooth HCI Snoop Log**: Geliştirici Seçenekleri'nden açılır, `adb bugreport` ile `btsnoop_hci.log` çekilir ve Wireshark'ta `btatt.opcode == 0x52 || btatt.opcode == 0x1b` display filter ile tüm write/notify paketleri analiz edilir.

---

## 6. Adım 5 — Raw Byte Analizi (Bit-Level Decoding)

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Framing / Header** | Çerçeveleme / paketin başına eklenen sıra numarası, uzunluk ve komut kimliği gibi meta veriler. |
| **Single-Frame / Segmented Packet** | Tek MTU içine sığan paket / MTU'yu aştığı için birden fazla parçaya (`chunk`) bölünmüş paket. |
| **Flag (`0x40`, `0x80`)** | Tek bir bitin açık/kapalı olmasıyla durum (ör. "parçalı paket" veya "son parça") bildiren işaret biti. |
| **Sequence (`seq`)** | Her pakette 1 artan sıra numarası (0–255); kayıp veya parçalı paketleri birleştirmede kullanılır. |
| **HSV (Hue / Saturation / Value)** | Renk tonu (0–360°), doygunluk (%0–100) ve parlaklık (%0–100) cinsinden renk modeli. |
| **Bit Shifting (`<<`, `>>`) & Bitmask (`&`)** | İki sayıyı tek 16-bit tam sayıya sıkıştırmak veya geri ayırmak için bit kaydırma ve maskeleme işlemleri. |
| **Byte Map** | Bir paketteki her byte pozisyonunun hangi alana karşılık geldiğini gösteren şema. |

</details>

Yakalanan raw hex verisini üç katmana ayırarak çözdük:

### Katman 1: Zengge Transport v0 Framing
Logdaki şu iki sayı framing header'ını doğrudan ele verdi:
- `payload` uzunluğu = **`67 byte`**
- Toplam BLE write uzunluğu (`长度`) = **`75 byte`**
- Fark = **`8 byte` Transport v0 header** (`writeVersion: 0`, `cmdId = 11 = 0x0B`).

#### Single-Frame Packet (`payload.count + 8 <= MTU`)
```text
Byte:   [ 0 ] [ 1 ] [ 2 ] [ 3 ] [   4   ] [   5   ] [    6    ] [   7   ] [ 8 ... ]
Field:   0x00   seq  0x80  0x00   len_hi    len_lo    len + 1     cmdId    payload
```
67-byte `E5 03` payload'ı için:
- `totalLen` = `67` = `0x00 0x43`
- `chunkLen + 1` = `68` = `0x44`
- `cmdId` = `0x0B`
- Header: `00 <seq> 80 00 00 43 44 0B` (8 byte) + 67 byte payload = **75 byte**.

#### Segmented Packet (`payload.count + 8 > MTU`)
100 piksellik bir hardware animation (`E5 02`) tam **`309 byte`** payload üretir (`309 + 8 = 317 > 182`). Bu durumda byte 0'daki `0x40` (segmented) flag'i açılır ve paket `182 B` + `140 B` olarak iki chunk halinde (~12 ms arayla) gönderilir:

```text
First:  40 <seq> 00 00 <total_hi> <total_lo> <chunk+1> <cmdId> <payload[0 .. MTU-8]>
Middle: 40 <seq> <idx_hi>        <idx_lo>    <chunk>   <payload...>
Last:   40 <seq> <idx_hi | 0x80> <idx_lo>    <chunk>   <payload...>
```

### Katman 2: Compact 3-Byte HSV Packing (`22 44 64` Çözümü)
Solid color paketinde `E5 03 00 00 00 00 14` (`0x14 = 20` segment) header'ından sonra 20 kez tekrar eden 3-byte blok `22 44 64` idi:
- 3. byte (`0x64` = `100`): **Value / Brightness** (`0..100`; parlaklığı %50'ye çektiğimizde `0x32` oldu).
- İlk 2 byte (`0x2244` = `8772`, binary `0010 0010 0100 0100`):
  - Hue (`0..360`) 9 bit gerektirir (`2^9 = 512`), Saturation (`0..100`) 7 bit gerektirir (`2^7 = 128`). Toplam: **`9 + 7 = 16 bit = 2 byte`**.
  - Üst 9 bit: `8772 >> 7 = 68` -> **Hue = 68°**
  - Alt 7 bit: `8772 & 0x7F = 68` -> **Saturation = 68%**

Packing formülü:
```swift
let packed = (hue << 7) | sat         // hue: 0..360, sat: 0..100
let hsHi   = UInt8((packed >> 8) & 0xFF)
let hsLo   = UInt8(packed & 0xFF)
let val    = UInt8(brightness)        // 0..100
```

Doğrulama tablosu:

| Renk | Hue | Sat | Val | `(hue << 7) \| sat` | 3-Byte Hex |
| --- | --- | --- | --- | --- | --- |
| Kırmızı | `0°` | `100%` | `100%` | `0x0064` | `00 64 64` |
| Yeşil | `120°` | `100%` | `100%` | `0x3C64` | `3C 64 64` |
| Turkuaz | `180°` | `100%` | `100%` | `0x5A64` | `5A 64 64` |
| Mavi | `240°` | `100%` | `100%` | `0x7864` | `78 64 64` |
| Off Pixel | `0°` | `0%` | `0%` | `0x0000` | `00 00 00` |

### Katman 3: Doğrulanmış Komut Tablosu

| Komut | `cmdId` | Payload Layout | Toplam Boyut | Kritik Notlar |
| --- | --- | --- | --- | --- |
| **Power ON / OFF** | `0x0B` | `E0 01 00 23` (ON) / `E0 01 00 24` (OFF) + `10 x 0x00` | 14 B (framed 22 B) | Tek pakette anında tepki |
| **Solid / 20-Segment** | `0x0B` | `E5 03 00 00 00 00 14` + `20 x (hs_hi hs_lo V)` | 67 B (framed 75 B) | Tek BLE paketine sığar (`<= 182 B` MTU); live streaming için ideal |
| **Hardware Animation** | `0x0B` | `E5 02 00 <bri> <mode 1..12> <dir 1..6> <spd> 00 <N>` + `N x (hs_hi hs_lo V)` | `9 + 3N` B (100 LED = 309 B) | `dir=01` fwd, `02` rev, `03` center-out, **`05` = 60 FPS Hardware Bounce** |
| **Hardware Mic Music** | `0x0A` | `E1 05 <on> <bri> <mode> 00 <dir> <sens> [17x00] A1 00 00 00 06 [6x A1 hs_hi hs_lo V]` | 54 B | Kapatırken hemen `E5 03` yazılmazsa şerit sessiz `0x62` modunda karanlık kalır |
| **State Query** | `0x0A` | `EA 81` | 2 B | `0xFF02`'den 27-byte `15/16 EA 81` state notification döndürür |

#### `EA 81` State Notification Byte Map (27 Byte)
```text
Byte:   0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 ...
Örnek: ea 81 02 00 4c 03 23 a3 06 3c f0 00 00 64 00 00 00 00 64 ...
       └──┘  │  └──┘  │  │  │  │  │           │           └──┘
       Header│   PID  │  │  │  │  └─ Speed    └─ Bright.  └─ LED Count (0x0064 = 100)
             │(0x004C)│  │  │  └─ Sub-mode
             └─ Ver   │  │  └─ Mode (`0xA3` E5-03, `0x70` E5-02, `0x62` Mic)
                      │  └─ Power (`0x23` ON, `0x24` OFF)
                      └─ LED Protocol Version (`0x03`)
```

---

## 7. Adım 6 — Vendor App Kapalıyken Standalone Live Doğrulama

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **Process** | İşletim sisteminde çalışan uygulama süreci. |
| **Standalone Script** | Başka bir uygulamaya veya projeye bağlı olmadan tek başına çalışan test betiği. |
| **Codec (Encoder / Decoder)** | Anlamlı değerleri (ör. HSV renk) BLE byte paketine çeviren ve tersini yapan kod modülü. |
| **Replay / Live Doğrulama** | Üretilen paketleri doğrudan fiziksel cihaza gönderip beklenen fiziksel tepkiyi teyit etme. |

</details>

Teoriyi doğrulamak için `ZENGGE.app` process'ini tamamen kapattık ve yalnızca yukarıdaki codec'i kullanan standalone bir Swift `CoreBluetooth` script'iyle sırayla şu komutları yolladık:
1. `E5 03` Tam Kırmızı (75 B single packet)
2. `E5 03` Tam Turkuaz (75 B single packet)
3. `E5 03` 20-Segment Gökkuşağı (75 B single packet)
4. `E5 02` 100-Pixel Flow Animation (`[182 B, 140 B]` segmented packet)
5. `E0 01` Power OFF -> Power ON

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

Fiziksel şerit her pakette anında tepki verdi. Vendor app bağımlılığı tamamen ortadan kalktı.

---

## 8. Adım 7 — Paketleri Nasıl Kullandık? (BLE V-Sync, Physics, Arcade ve Mimari)

<details open>
<summary><strong>Bu Bölümdeki Terimler (Sözlük)</strong></summary>

| Terim | Türkçe Karşılığı ve Kısa Açıklama |
| --- | --- |
| **MCU (Microcontroller)** | LED kontrolcü kutusunun içindeki küçük mikrodenetleyici işlemci. |
| **Framebuffer** | Her pikselin o anki rengini tutan canlı görüntü tamponu (burada 20x1 LED şerit). |
| **Blind Timer** | Karşı cihazın hazır olup olmadığını kontrol etmeden sabit aralıkla sürekli paket yollayan kör zamanlayıcı. |
| **Throughput Benchmark / RTT** | Veri akış hızı ölçümü / Round-Trip Time (paketin gidip onayının geri dönme süresi, ms). |
| **Packet Drop / Bufferbloat** | İşlenemeden düşen paket / gönderim kuyruğunun şişip gecikme (latency) biriktirmesi. |
| **Closed-Loop ACK Pacing (BLE V-Sync)** | Bir sonraki frame'i ancak cihazın önceki frame onayını (`ACK`) göndermesinden sonra tetikleyen kapalı döngü senkronizasyon. |
| **Watchdog** | Bir ACK paketi yolda kaybolursa akışın kilitlenmesini önleyen zaman aşımı kurtarıcısı (160 ms). |
| **Zero-Allocation** | Her frame'de geçici bellek ayırıp çöp üretmeden doğrudan tek hedef buffer'a yazma tekniği. |
| **`dt` (Delta Time) & Jitter** | İki kare arasında gerçekten geçen süre / BLE gecikmesindeki anlık dalgalanma. |
| **Input Buffer** | Oyunlarda kare arasına denk gelen tuş basışlarını kısa süre (160 ms) saklayıp kaçırmayan tampon. |
| **UI Re-Render / Single-Pass Canvas** | Arayüzün yeniden çizilmesi / 20 LED'i tek GPU çizim çağrısında çizen hafif tuval. |
| **Exclusive Mode Ownership** | Aynı anda tek bir modun (ör. oyun veya efekt) BLE hattına sahip olmasını sağlayan kilit. |

</details>

`E5` protokolünü çözdükten sonra elimizde iki farklı kullanım modeli vardı:
1. **On-Controller Hardware Engine (`E5 02`)**: Controller'ın kendi MCU'sunda **60 FPS** çalışan 100-pixel sahneler ve native Bounce (`dir=05`).
2. **20x1 Live Framebuffer (`E5 03`)**: Tam 20 segment yalnızca `75 byte` olduğu için (`<= 182 B` MTU) segmentation gerektirmiyor — odadaki LED şeridi macOS veya iOS cihaz tarafından gerçek zamanlı sürülebilen **20 piksellik bir display** gibi kullanılabiliyor.

### Mühendislik Sorunu: Live FX ve Oyunlarda Latency Neden Oluştu?
İlk live physics ve arcade denemesinde fixed/blind timer (`30–70 ms`) ile sürekli `E5 03` basınca gözle görülür takılma ve input lag oluştu. Controller üzerinde doğrudan throughput benchmark'ı çalıştırıp darboğazı milisaniye bazında ölçtük:

| Streaming Yöntemi | Gönderilen Frame | Controller ACK (`16 EA 81`) | Packet Drop | Ortalama RTT | Sonuç |
| --- | --- | --- | --- | --- | --- |
| **Blind Timer (`30 ms`)** | 20 frame (`596 ms`) | 8 / 20 | **%60 drop** | TX queue saturation | Bufferbloat, input lag, stutter |
| **Closed-Loop BLE V-Sync** | 20 frame (`1.67 s`) | **20 / 20** | **%0 drop** | **83.4 ms** (`63–90 ms`, ~12–16 FPS) | Zero backlog, anlık tepki |

### Çözüm: Closed-Loop BLE V-Sync Mimarisi
Controller her `E5 03` frame'ini işleyip LED'lere bastıktan hemen sonra `0xFF02` üzerinden `16 EA 81` notification'ı gönderiyordu. Bu ACK'yi doğrudan **hardware V-Sync sinyali** olarak kullandık:

```mermaid
sequenceDiagram
    participant Engine as Physics / Arcade Engine (dt)
    participant BLE as BLEManager (75B Zero-Alloc)
    participant LED as JACK V0.1 (0x004C)

    Engine->>BLE: 1. Gerçek dt ile frame hesapla
    BLE->>LED: TX 0xFF01: E5 03 (75 B, single packet)
    Note over BLE: isLiveFrameInFlight = true (160ms watchdog)
    LED-->>BLE: RX 0xFF02: 16 EA 81 (commit edildi, ~63-85ms)
    BLE->>Engine: frameStep()
    Engine->>BLE: 2. Bir sonraki frame'i anında gönder
```

Maksimum performans ve minimum kaynak tüketimi için dört ek optimizasyon uyguladık:
1. **Zero-Allocation Packet Encoder (`encodeLiveSegmentsPacket`)**: Her frame'de ara array oluşturmak yerine 8-byte Transport v0 header + 7-byte `E5 03` header + 60-byte packed HSV doğrudan tek bir 75-byte `Data` buffer'ına (`withUnsafeMutableBytes`) yazılır.
2. **Real `dt` Physics & 160 ms Input Buffer**: BLE jitter 60 ms de olsa 90 ms de olsa fizik motoru gerçek `CACurrentMediaTime()` delta'sına göre ilerler; oyunlarda basılan tuşlar `160 ms` buffer'lanarak iki BLE frame'i arasına denk gelen vuruşlar kaçmaz.
3. **UI Re-Render İzolasyonu**: Streaming sırasında gelen her `16 EA 81` ACK'si ana SwiftUI view'ını yeniden render etmez, yalnızca single-pass `Canvas` strip preview güncellenir; arka plandaki ağır Gaussian `blur` yerine GPU-dostu `RadialGradient` kullanılır (idle **%0.0 CPU**, stripped native binary **1.2 MB**).
4. **Exclusive Mode Ownership (`claimExclusiveControl`)**: Solid, Segment Painter, Live FX, Arcade, Smart Modes, Mic VU veya Pomodoro başladığında rakip stream loop'ları otomatik ve temiz şekilde durdurulur; BLE komutları asla çakışmaz.

### Kod Haritası: Wire Byte'larından Uygulamaya

| Katman | Dosya | Görev |
| --- | --- | --- |
| **Protocol Codec** | [`ZenggeProtocol.swift`](../Sources/Yaldir/Models/ZenggeProtocol.swift) | `5A00` parser, `packHS`, `E0 01`, `E5 02`, `E5 03`, `E1 05`, `EA 81`, v0 segmentation ve zero-alloc 75B encoder |
| **BLE & V-Sync Core** | [`BLEManager.swift`](../Sources/Yaldir/Bluetooth/BLEManager.swift) | Auto-scan/reconnect, MTU negotiation wait, slider throttle, closed-loop ACK pacing + 160ms watchdog |
| **Live Physics Engine** | [`LiveEffectsEngine.swift`](../Sources/Yaldir/Engine/LiveEffectsEngine.swift) | `E5 03` üzerinde 9 gerçek zamanlı physics/shader efekti (Bounce, Gravity, Collider, Fire, Matrix, Plasma, Heartbeat, Lightning, Strobe) |
| **1D LED Arcade Engine** | [`LEDGameEngine.swift`](../Sources/Yaldir/Engine/LEDGameEngine.swift) | Fiziksel şerit üzerinde LED Pong (1P/2P), Reflex Hunter, Tug of War ve Simon Color Memory |
| **Smart Telemetry & Audio** | [`SmartModesEngine.swift`](../Sources/Yaldir/Engine/SmartModesEngine.swift), [`MacAudioReactiveEngine.swift`](../Sources/Yaldir/Engine/MacAudioReactiveEngine.swift) | CPU/Battery gauge, 20-LED saat, 4-7-8 nefes, circadian solar, Morse beacon ve `AVAudioEngine` live mic VU |
| **Focus & Localhost API** | [`FocusTimerEngine.swift`](../Sources/Yaldir/Engine/FocusTimerEngine.swift), [`LocalAPIServer.swift`](../Sources/Yaldir/Server/LocalAPIServer.swift) | Pomodoro progress bar, Sleep Fade, Sunrise ve `127.0.0.1:55770` localhost REST API |
| **iOS Companion & Motion** | [`iOS/IOSMotionEngine.swift`](../iOS/IOSMotionEngine.swift), [`iOS/`](../iOS/) | Ortak çekirdek üzerine `CoreMotion` gyro tilt ball, target catch, shake trigger ve Taptic haptics |

---

## İleri Okuma & Kaynaklar

- Herhangi Bir BLE Cihaz İçin Genel Rehber: [BLE_SNIFFING_PLAYBOOK.md](BLE_SNIFFING_PLAYBOOK.md)
- Yapay Zeka Agent Skill'i (`ble-protocol-decoder`): [.agents/skills/ble-protocol-decoder/SKILL.md](../.agents/skills/ble-protocol-decoder/SKILL.md)
- Türkçe Ana Dokümantasyon: [README.md](../README.md) · [English Guide](REVERSE_ENGINEERING_GUIDE.en.md)
- Hazır Universal macOS Sürümü: [Releases](https://github.com/atakanargn/yaldir-led-controller/releases/latest)

# BLE TX/RX Capture & Wireshark Reference

## 1. Capture Channel Selection Matrix

| Environment | Best Tool | Overhead | Captures |
| --- | --- | --- | --- |
| macOS (vendor app runs on Mac) | `open -n -a "<App>.app" --stderr /tmp/ble.log` | Zero setup | App-logged TX/RX hex & MTU |
| macOS (silent vendor app) | **PacketLogger** (*Additional Tools for Xcode*) | Low | Full kernel HCI/ATT TX & RX |
| Android phone + vendor app | **Bluetooth HCI Snoop Log** (`adb bugreport`) | Low | Full ATT/GATT TX & RX (`btsnoop_hci.log`) |
| Standalone remote / two-device BLE | **Nordic nRF52840 Dongle** + Wireshark nRF Sniffer | Hardware (~$10) | Over-the-air unencrypted BLE packets |

## 2. Wireshark Display Filters for BLE ATT

Filter strictly to application writes and device notifications:

```text
btatt.opcode == 0x52 || btatt.opcode == 0x12 || btatt.opcode == 0x1b || btatt.opcode == 0x1d
```

| ATT Opcode | Name | Direction | Meaning |
| --- | --- | --- | --- |
| `0x12` | Write Request | Host -> Device (`TX`) | `WriteWithResponse` |
| `0x52` | Write Command | Host -> Device (`TX`) | `WriteWithoutResponse` (common for high-FPS streaming) |
| `0x1b` | Handle Value Notification | Device -> Host (`RX`) | `Notify` (unacknowledged push) |
| `0x1d` | Handle Value Indication | Device -> Host (`RX`) | `Indicate` (acknowledged push) |
| `0x0a` / `0x0b` | Read Request / Response | Both | Characteristic read |

Filter to a single GATT attribute handle once identified (e.g. `0x0012`):

```text
btatt.handle == 0x0012
```

## 3. Android HCI Snoop Extraction Commands

```bash
# 1. Enable "Bluetooth HCI snoop log" in Android Developer Options, then toggle Bluetooth OFF/ON.
# 2. Perform single-variable controlled tests with ~1s pauses.
# 3. Extract bugreport and locate btsnoop_hci.log:
adb bugreport /tmp/bugreport.zip
unzip -o /tmp/bugreport.zip "FS/data/misc/bluetooth/logs/*" -d /tmp/hci_extract
ls -lh /tmp/hci_extract/FS/data/misc/bluetooth/logs/
```

## 4. Common Checksum & Framing Patterns in Consumer BLE Devices

| Pattern | Formula / Signature | Typical Hardware |
| --- | --- | --- |
| Sum-8 | `sum(payload) & 0xFF` | Generic RGB bulbs, simple smart plugs |
| Two's Complement Sum-8 | `(-sum(payload)) & 0xFF` | Serial-over-BLE bridges |
| XOR-8 | `b0 ^ b1 ^ ... ^ bn` | Smart scales, fitness bands |
| CRC-16/MODBUS | Init `0xFFFF`, poly `0xA001` (LE) | Industrial sensors, standing desks, BMS |
| Framed Transport v0 | `00 <seq> 80 00 <len_hi> <len_lo> <len+1> <cmdId> <payload>` | Zengge / SurpLife BLE v7 (`0xFFFF`) |
| 9+7 Bit HSV Packing | `packed = (hue << 7) \| sat` + `val` | Zengge `E5` (`Product 0x004C`) |

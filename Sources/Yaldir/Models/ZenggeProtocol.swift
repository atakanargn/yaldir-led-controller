import Foundation

/// Wire-verified Zengge BLE v7 / Product 0x004C (76) protocol encoder & decoder.
enum ZenggeProtocol {
    static let serviceUUID = "FFFF"
    static let writeCharUUID = "FF01"
    static let notifyCharUUID = "FF02"
    static let serviceDataUUID = "5A00"

    static let cmdIdQuery: UInt8 = 0x0A
    static let cmdIdControl: UInt8 = 0x0B

    // MARK: - HSV Packing

    /// Packs (hue 0..360, sat 0..100) into big-endian 16-bit `(hue << 7) | sat`.
    static func packHS(hue: Int, sat: Int) -> (UInt8, UInt8) {
        let h = max(0, min(360, hue))
        let s = max(0, min(100, sat))
        let packed = (h << 7) | s
        return (UInt8((packed >> 8) & 0xFF), UInt8(packed & 0xFF))
    }

    static func packHSV(_ color: HSVColor, masterBrightness: Double = 100.0) -> (UInt8, UInt8, UInt8) {
        let (hi, lo) = packHS(hue: color.clampedHue, sat: color.clampedSaturation)
        let scaledV = Int((color.value * max(0, min(100, masterBrightness)) / 100.0).rounded())
        let v = UInt8(max(0, min(100, scaledV)))
        return (hi, lo, v)
    }

    // MARK: - Payloads

    /// State query (`EA 81`, cmdId = 0x0A).
    static func stateQueryPayload() -> [UInt8] {
        [0xEA, 0x81]
    }

    /// Music state query (`E1 06`, cmdId = 0x0A).
    static func musicStateQueryPayload() -> [UInt8] {
        [0xE1, 0x06]
    }

    /// Power toggle (`E0 01 00 23/24 ...`, 14 bytes, cmdId = 0x0B).
    static func powerPayload(isOn: Bool) -> [UInt8] {
        [0xE0, 0x01, 0x00, isOn ? 0x23 : 0x24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    }

    /// Solid color applied across all 20 strip segments (`E5 03`, 67 bytes, cmdId = 0x0B).
    static func solidColorPayload(_ color: HSVColor) -> [UInt8] {
        let segments = Array(repeating: color, count: 20)
        return segmentColorsPayload(segments, masterBrightness: 100.0)
    }

    /// Per-segment static color payload (`E5 03`, 20 × 3-byte HSV entries, 67 bytes, cmdId = 0x0B).
    static func segmentColorsPayload(_ segments: [HSVColor], masterBrightness: Double = 100.0) -> [UInt8] {
        let count = 20
        var out: [UInt8] = [0xE5, 0x03, 0x00, 0x00, 0x00, 0x00, UInt8(count)]
        out.reserveCapacity(7 + count * 3)
        for i in 0..<count {
            let c = i < segments.count ? segments[i] : (segments.last ?? .off)
            let (hi, lo, v) = packHSV(c, masterBrightness: masterBrightness)
            out.append(hi)
            out.append(lo)
            out.append(v)
        }
        return out
    }

    /// Zero-intermediate-allocation 75-byte BLE v0 framed packet for high-FPS live 20-zone streaming.
    @inline(__always)
    static func encodeLiveSegmentsPacket(
        _ segments: [HSVColor],
        masterBrightness: Double,
        seq: UInt8
    ) -> Data {
        var data = Data(count: 75)
        let briScale = max(0.0, min(100.0, masterBrightness)) / 100.0
        data.withUnsafeMutableBytes { raw in
            guard let ptr = raw.baseAddress?.assumingMemoryBound(to: UInt8.self) else { return }
            // Transport v0 single-frame header (8 bytes): totalLen = 67 (0x0043), len+1 = 68 (0x44), cmdId = 0x0B
            ptr[0] = 0x00
            ptr[1] = seq
            ptr[2] = 0x80
            ptr[3] = 0x00
            ptr[4] = 0x00
            ptr[5] = 0x43
            ptr[6] = 0x44
            ptr[7] = cmdIdControl
            // E5 03 header (7 bytes)
            ptr[8] = 0xE5
            ptr[9] = 0x03
            ptr[10] = 0x00
            ptr[11] = 0x00
            ptr[12] = 0x00
            ptr[13] = 0x00
            ptr[14] = 0x14

            let segCount = segments.count
            let fallback = segments.last ?? .off
            var offset = 15
            for i in 0..<20 {
                let c = i < segCount ? segments[i] : fallback
                let h = max(0, min(360, Int(c.hue.rounded())))
                let s = max(0, min(100, Int(c.saturation.rounded())))
                let packed = (h << 7) | s
                let v = max(0, min(100, Int((c.value * briScale).rounded())))
                ptr[offset] = UInt8((packed >> 8) & 0xFF)
                ptr[offset + 1] = UInt8(packed & 0xFF)
                ptr[offset + 2] = UInt8(v)
                offset += 3
            }
        }
        return data
    }

    /// Hardware animated scene payload (`E5 02`, up to 100 pixels, segmented transport, cmdId = 0x0B).
    static func animationPayload(
        mode: UInt8,
        direction: UInt8,
        speed: Int,
        brightness: Int,
        pixels: [HSVColor]
    ) -> [UInt8] {
        let clampedPixels = Array(pixels.prefix(100))
        let count = max(1, clampedPixels.count)
        let bri = UInt8(max(1, min(100, brightness)))
        let spd = UInt8(max(1, min(100, speed)))
        let dir = max(UInt8(1), min(UInt8(6), direction))
        var out: [UInt8] = [0xE5, 0x02, 0x00, bri, mode, dir, spd, 0x00, UInt8(count)]
        out.reserveCapacity(9 + count * 3)
        for p in clampedPixels {
            let (hi, lo, v) = packHSV(p)
            out.append(hi)
            out.append(lo)
            out.append(v)
        }
        return out
    }

    /// Built-in hardware microphone music mode (`E1 05`, 54 bytes with 6 colors, cmdId = 0x0A).
    static func musicPayload(
        enabled: Bool,
        mode: UInt8,
        brightness: Int,
        sensitivity: Int,
        direction: UInt8 = 0x00,
        palette: [HSVColor] = [.red, .magenta, .blue, .cyan, .green, .yellow]
    ) -> [UInt8] {
        let colors = Array(palette.prefix(6))
        var out: [UInt8] = [
            0xE1, 0x05,
            enabled ? 0x01 : 0x00,
            UInt8(max(1, min(100, brightness))),
            mode,
            0x00,
            direction,
            UInt8(max(0, min(100, sensitivity)))
        ]
        out.append(contentsOf: Array(repeating: UInt8(0x00), count: 17))
        // Background black
        out.append(contentsOf: [0xA1, 0x00, 0x00, 0x00])
        out.append(UInt8(colors.count))
        for c in colors {
            let (hi, lo, v) = packHSV(c)
            out.append(contentsOf: [0xA1, hi, lo, v])
        }
        return out
    }

    // MARK: - Transport v0 Framing (Single & Segmented)

    /// Wraps payload in Zengge BLE v0 transport frames, automatically segmenting when payload + 8 > packetSize.
    static func wrapTransportV0(
        payload: [UInt8],
        seq: UInt8,
        cmdId: UInt8,
        mtu: Int
    ) -> [Data] {
        let packetSize = min(max(mtu, 20), 255)
        let totalLen = payload.count

        if totalLen + 8 <= packetSize {
            var pkt: [UInt8] = [
                0x00,
                seq,
                0x80, 0x00,
                UInt8((totalLen >> 8) & 0xFF),
                UInt8(totalLen & 0xFF),
                UInt8((totalLen + 1) & 0xFF),
                cmdId
            ]
            pkt.append(contentsOf: payload)
            return [Data(pkt)]
        }

        var packets: [Data] = []
        let firstDataLen = max(1, packetSize - 8)
        var first: [UInt8] = [
            0x40,
            seq,
            0x00, 0x00,
            UInt8((totalLen >> 8) & 0xFF),
            UInt8(totalLen & 0xFF),
            UInt8((firstDataLen + 1) & 0xFF),
            cmdId
        ]
        first.append(contentsOf: payload[0..<firstDataLen])
        packets.append(Data(first))

        var offset = firstDataLen
        var segIndex: UInt16 = 1
        let maxSubData = max(1, packetSize - 5)

        while offset < totalLen {
            let remaining = totalLen - offset
            let chunkLen = min(maxSubData, remaining)
            let isLast = (offset + chunkLen) >= totalLen
            let fragCtrl: UInt16 = isLast ? (segIndex | 0x8000) : segIndex

            var sub: [UInt8] = [
                0x40,
                seq,
                UInt8((fragCtrl >> 8) & 0xFF),
                UInt8(fragCtrl & 0xFF),
                UInt8(chunkLen & 0xFF)
            ]
            sub.append(contentsOf: payload[offset..<(offset + chunkLen)])
            packets.append(Data(sub))

            offset += chunkLen
            segIndex += 1
        }

        return packets
    }

    // MARK: - Notification & Service Data Parsing

    struct ParsedNotification {
        let cmdId: UInt8
        let payload: [UInt8]
    }

    static func unwrapNotification(_ data: Data) -> ParsedNotification? {
        let bytes = [UInt8](data)
        guard bytes.count >= 8 else { return nil }
        let version = bytes[0] & 0x03
        let headerLen = (version == 1) ? 9 : 8
        guard bytes.count >= headerLen else { return nil }
        let cmdId = bytes[headerLen - 1]
        let payload = Array(bytes[headerLen...])
        return ParsedNotification(cmdId: cmdId, payload: payload)
    }

    static func parseEA81State(_ payload: [UInt8]) -> LEDDeviceState? {
        guard payload.count >= 20, payload[0] == 0xEA, payload[1] == 0x81 else {
            return nil
        }
        let productId = (UInt16(payload[3]) << 8) | UInt16(payload[4])
        let ledVersion = payload[5]
        let isOn = (payload[6] == 0x23)
        let rawMode = payload[7]
        let subMode = payload[8]
        let speed = Int(payload[9])
        let brightness = Int(payload[13])
        let ledCount = max(1, (Int(payload[17]) << 8) | Int(payload[18]))

        return LEDDeviceState(
            isPowerOn: isOn,
            rawModeByte: rawMode,
            subModeByte: subMode,
            speed: speed,
            brightness: brightness,
            productId: productId,
            ledVersion: ledVersion,
            ledCount: ledCount
        )
    }

    struct ServiceDataInfo {
        let macAddress: String
        let productId: UInt16
        let firmwareVersion: UInt8
        let ledVersion: UInt8
    }

    /// Parses 14-byte Zengge `0x5A00` service data: `sta ble_ver MAC[6] prod_hi prod_lo fw led_ver flags flags2`.
    static func parseServiceData(_ data: Data) -> ServiceDataInfo? {
        let b = [UInt8](data)
        guard b.count >= 12 else { return nil }
        let mac = b[2..<8].map { String(format: "%02X", $0) }.joined(separator: ":")
        let productId = (UInt16(b[8]) << 8) | UInt16(b[9])
        return ServiceDataInfo(
            macAddress: mac,
            productId: productId,
            firmwareVersion: b[10],
            ledVersion: b[11]
        )
    }
}

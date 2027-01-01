import XCTest
@testable import Yaldir

final class ProtocolTests: XCTestCase {
    func testHSVPacking() {
        let (hi, lo) = ZenggeProtocol.packHS(hue: 360, sat: 100)
        XCTAssertEqual((Int(hi) << 8) | Int(lo), (360 << 7) | 100)
        let clamped = ZenggeProtocol.packHS(hue: 999, sat: -5)
        XCTAssertEqual((Int(clamped.0) << 8) | Int(clamped.1), 360 << 7)
    }

    func testPowerPayload() {
        XCTAssertEqual(ZenggeProtocol.powerPayload(isOn: true), [0xE0, 0x01, 0x00, 0x23] + Array(repeating: 0, count: 10))
        XCTAssertEqual(ZenggeProtocol.powerPayload(isOn: false)[3], 0x24)
    }

    func testFastEncoderMatchesGenericFraming() {
        let segments = (0..<20).map { HSVColor(hue: Double($0) * 18, saturation: 90, value: Double($0) * 5) }
        for brightness in [0.0, 37.0, 100.0] {
            let fast = ZenggeProtocol.encodeLiveSegmentsPacket(segments, masterBrightness: brightness, seq: 7)
            let generic = ZenggeProtocol.wrapTransportV0(
                payload: ZenggeProtocol.segmentColorsPayload(segments, masterBrightness: brightness),
                seq: 7, cmdId: ZenggeProtocol.cmdIdControl, mtu: 182
            )
            XCTAssertEqual(generic, [fast])
        }
    }

    func testSegmentedTransportReassembles() {
        let payload = ZenggeProtocol.animationPayload(
            mode: 6, direction: 5, speed: 50, brightness: 90,
            pixels: Array(repeating: .cyan, count: 100)
        )
        XCTAssertEqual(payload.count, 309)
        let frames = ZenggeProtocol.wrapTransportV0(payload: payload, seq: 1, cmdId: 0x0B, mtu: 182).map { [UInt8]($0) }
        XCTAssertEqual(frames.count, 2)
        XCTAssertTrue(frames.allSatisfy { $0.count <= 182 && $0[0] == 0x40 })
        XCTAssertEqual(frames.last?[2], 0x80)
        XCTAssertEqual(Array(frames[0][8...]) + frames.dropFirst().flatMap { $0[5...] }, payload)
    }

    func testStateParsing() {
        var payload = [UInt8](repeating: 0, count: 20)
        payload.replaceSubrange(0..<8, with: [0xEA, 0x81, 1, 0x00, 0x4C, 3, 0x23, 0x62])
        payload[18] = 100
        let state = ZenggeProtocol.parseEA81State(payload)
        XCTAssertEqual(state?.isPowerOn, true)
        XCTAssertEqual(state?.productId, 0x004C)
        XCTAssertEqual(state?.ledCount, 100)
        XCTAssertNil(ZenggeProtocol.parseEA81State([0xEA, 0x81]))
    }
}

import Combine
import XCTest
@testable import Yaldir

@MainActor
final class RuntimeTests: XCTestCase {
    func testEffectResumesAfterReconnect() {
        let ble = BLEManager(usesBluetooth: false)
        ble.status = .connected("test")
        var steps = 0
        ble.startFrameLoop { steps += 1 }
        XCTAssertEqual(steps, 1)
        ble.status = .idle
        ble.status = .connected("test")
        XCTAssertEqual(steps, 2)
        ble.stopFrameLoop()
        ble.status = .idle
        ble.status = .connected("test")
        XCTAssertEqual(steps, 2)
    }

    func testPreviewTimerNeedsVisibleWindow() {
        let ble = BLEManager(usesBluetooth: false)
        ble.startFrameLoop {}
        XCTAssertFalse(ble.isPreviewTimerRunning)
    }

    func testNewFrameDoesNotInvalidateEngineObservers() {
        let ble = BLEManager(usesBluetooth: false)
        let fx = LiveEffectsEngine()
        fx.attach(to: ble)
        fx.start(.auroraPlasma)
        var engineChanges = 0, frameChanges = 0
        let a = fx.objectWillChange.sink { engineChanges += 1 }
        let b = fx.frame.objectWillChange.sink { frameChanges += 1 }
        ble.frameStep?()
        XCTAssertEqual(engineChanges, 0)
        XCTAssertGreaterThan(frameChanges, 0)
        a.cancel(); b.cancel()
        fx.stop()
    }

    func testStartingAnotherModeStopsTheEffect() {
        let ble = BLEManager(usesBluetooth: false)
        let fx = LiveEffectsEngine()
        fx.attach(to: ble)
        fx.start(.heartbeat)
        ble.applySolidColor(.red)
        XCTAssertFalse(fx.isRunning)
        XCTAssertNil(ble.frameStep)
    }

    func testLocalAPIResponds() async throws {
        let ble = BLEManager(usesBluetooth: false)
        let fx = LiveEffectsEngine()
        fx.attach(to: ble)
        let server = LocalAPIServer()
        server.port = 55871
        server.attach(ble: ble, liveFX: fx)
        server.start()
        defer { server.stop() }
        for _ in 0..<50 where !server.isRunning { try await Task.sleep(nanoseconds: 20_000_000) }
        XCTAssertTrue(server.isRunning, server.errorMessage ?? "not ready")

        for _ in 0..<20 {
            var request = URLRequest(url: URL(string: "http://127.0.0.1:55871/color")!, timeoutInterval: 3)
            request.httpMethod = "POST"
            request.httpBody = Data(##"{"hex":"#FF0000"}"##.utf8)
            let (data, response) = try await URLSession.shared.data(for: request)
            XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 200)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            XCTAssertEqual(json?["hex"] as? String, "#FF0000")
        }
    }
}

import Foundation
import Network

/// Lightweight localhost-only (`127.0.0.1:55770`) HTTP REST API for Apple Shortcuts, Raycast, CI webhooks, and scripts.
@MainActor
final class LocalAPIServer: ObservableObject {
    @Published var isRunning: Bool = false
    @Published var port: UInt16 = 55770
    @Published var lastRequestLog: String = ""
    @Published var errorMessage: String? = nil

    private var listener: NWListener?
    private weak var ble: BLEManager?
    private weak var liveFX: LiveEffectsEngine?

    func attach(ble: BLEManager, liveFX: LiveEffectsEngine) {
        self.ble = ble
        self.liveFX = liveFX
    }

    func start() {
        stop()
        errorMessage = nil
        do {
            let params = NWParameters.tcp
            params.requiredLocalEndpoint = NWEndpoint.hostPort(host: .ipv4(.loopback), port: NWEndpoint.Port(rawValue: port)!)
            let newListener = try NWListener(using: params)
            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    switch state {
                    case .ready:
                        self?.isRunning = true
                        self?.errorMessage = nil
                    case .failed(let err):
                        self?.isRunning = false
                        self?.errorMessage = err.localizedDescription
                    case .cancelled:
                        self?.isRunning = false
                    default:
                        break
                    }
                }
            }
            newListener.newConnectionHandler = { [weak self] conn in
                Task { @MainActor in
                    self?.handleConnection(conn)
                }
            }
            newListener.start(queue: .main)
            listener = newListener
        } catch {
            errorMessage = error.localizedDescription
            isRunning = false
        }
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
    }

    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .main)
        receiveRequest(on: connection, buffer: Data())
        // Drop clients that never finish their request.
        DispatchQueue.main.asyncAfter(deadline: .now() + 10) { connection.cancel() }
    }

    /// Headers and body can arrive in separate TCP segments, so reading continues until the request is complete.
    private func receiveRequest(on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, isComplete, error in
            Task { @MainActor in
                let received = buffer + (data ?? Data())
                guard let self, error == nil, received.count <= 65536 else {
                    connection.cancel()
                    return
                }
                guard Self.isCompleteRequest(received) else {
                    if isComplete {
                        connection.cancel()
                    } else {
                        self.receiveRequest(on: connection, buffer: received)
                    }
                    return
                }
                let response = self.routeHTTP(rawRequest: String(decoding: received, as: UTF8.self))
                connection.send(content: Data(response.utf8), completion: .contentProcessed { _ in
                    connection.cancel()
                })
            }
        }
    }

    static func isCompleteRequest(_ data: Data) -> Bool {
        guard let headerEnd = data.range(of: Data("\r\n\r\n".utf8)) else { return false }
        let headers = String(decoding: data[..<headerEnd.lowerBound], as: UTF8.self).lowercased()
        let lengthLine = headers.components(separatedBy: "\r\n").first { $0.hasPrefix("content-length:") }
        let expected = lengthLine.flatMap { Int($0.dropFirst(15).trimmingCharacters(in: .whitespaces)) } ?? 0
        return data.distance(from: headerEnd.upperBound, to: data.endIndex) >= expected
    }

    private func routeHTTP(rawRequest: String) -> String {
        let parts = rawRequest.components(separatedBy: "\r\n\r\n")
        let headerLines = (parts.first ?? "").components(separatedBy: "\r\n")
        let requestLine = headerLines.first ?? ""
        let tokens = requestLine.split(separator: " ")
        guard tokens.count >= 2 else {
            return jsonResponse(status: "400 Bad Request", body: ["error": "invalid request"])
        }

        let method = String(tokens[0]).uppercased()
        let path = String(tokens[1]).split(separator: "?").first.map(String.init) ?? "/"
        let bodyString = parts.count > 1 ? parts.dropFirst().joined(separator: "\r\n\r\n") : ""
        let jsonBody = (try? JSONSerialization.jsonObject(with: Data(bodyString.utf8))) as? [String: Any] ?? [:]

        lastRequestLog = "\(method) \(path)"

        guard let ble else {
            return jsonResponse(status: "503 Service Unavailable", body: ["error": "ble not attached"])
        }

        switch (method, path) {
        case ("GET", "/status"), ("GET", "/"):
            return jsonResponse(status: "200 OK", body: [
                "app": "yaldir-led-controller",
                "connected": ble.status.isConnected,
                "device": ble.connectedDeviceName,
                "power": ble.deviceState.isPowerOn,
                "mode": ble.activeMode.rawValue,
                "mtu": ble.negotiatedMTU,
                "rssi": ble.rssi,
                "colorHex": ble.selectedColor.hexString
            ])

        case ("POST", "/power"):
            if let on = jsonBody["on"] as? Bool {
                ble.setPower(on)
            } else {
                ble.togglePower()
            }
            return jsonResponse(status: "200 OK", body: ["ok": true, "power": ble.deviceState.isPowerOn])

        case ("POST", "/color"):
            var color = ble.selectedColor
            if let hex = jsonBody["hex"] as? String, let parsed = parseHexColor(hex) {
                color = parsed
            } else {
                if let h = (jsonBody["hue"] as? NSNumber)?.doubleValue { color.hue = h }
                if let s = (jsonBody["sat"] as? NSNumber)?.doubleValue { color.saturation = s }
                if let v = (jsonBody["val"] as? NSNumber)?.doubleValue { color.value = v }
            }
            ble.applySolidColor(color, throttled: false)
            return jsonResponse(status: "200 OK", body: ["ok": true, "hex": color.hexString])

        case ("POST", "/bounce"):
            let requested = (jsonBody["effect"] as? String) ?? "elasticBounce"
            let kind: LiveEffectKind
            switch requested.lowercased() {
            case "gravity", "gravitybounce": kind = .gravityBounce
            case "collider", "particlecollider": kind = .particleCollider
            case "fire", "proceduralfire": kind = .proceduralFire
            case "matrix", "matrixrain": kind = .matrixRain
            case "plasma", "auroraplasma": kind = .auroraPlasma
            case "heartbeat": kind = .heartbeat
            case "lightning": kind = .lightning
            case "strobe", "dualstrobe": kind = .dualStrobe
            default: kind = .elasticBounce
            }
            liveFX?.start(kind)
            return jsonResponse(status: "200 OK", body: ["ok": true, "effect": kind.rawValue])

        case ("POST", "/flash"):
            let hue = (jsonBody["hue"] as? NSNumber)?.doubleValue ?? 120.0
            let times = max(1, min(6, (jsonBody["times"] as? NSNumber)?.intValue ?? 3))
            triggerAlertFlash(hue: hue, times: times)
            return jsonResponse(status: "200 OK", body: ["ok": true, "flashes": times])

        default:
            return jsonResponse(status: "404 Not Found", body: [
                "error": "unknown route",
                "endpoints": ["GET /status", "POST /power", "POST /color", "POST /bounce", "POST /flash"]
            ])
        }
    }

    private func triggerAlertFlash(hue: Double, times: Int) {
        guard let ble else { return }
        let previousColor = ble.selectedColor
        let wasOn = ble.deviceState.isPowerOn
        let flashColor = HSVColor(hue: hue, saturation: 100, value: 100)

        for i in 0..<(times * 2) {
            let delay = Double(i) * 0.22
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak ble] in
                guard let ble else { return }
                let col = (i % 2 == 0) ? flashColor : HSVColor(hue: hue, saturation: 100, value: 8)
                ble.applySolidColor(col, throttled: false)
            }
        }
        let restoreDelay = Double(times * 2) * 0.22 + 0.1
        DispatchQueue.main.asyncAfter(deadline: .now() + restoreDelay) { [weak ble] in
            guard let ble else { return }
            ble.applySolidColor(previousColor, throttled: false)
            if !wasOn {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
                    ble.setPower(false)
                }
            }
        }
    }

    private func parseHexColor(_ raw: String) -> HSVColor? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "#", with: "")
        guard cleaned.count == 6, let val = UInt32(cleaned, radix: 16) else { return nil }
        let r = Double((val >> 16) & 0xFF) / 255.0
        let g = Double((val >> 8) & 0xFF) / 255.0
        let b = Double(val & 0xFF) / 255.0
        let maxC = max(r, max(g, b))
        let minC = min(r, min(g, b))
        let delta = maxC - minC
        var h: Double = 0
        if delta > 0 {
            if maxC == r { h = 60.0 * (((g - b) / delta).truncatingRemainder(dividingBy: 6)) }
            else if maxC == g { h = 60.0 * (((b - r) / delta) + 2) }
            else { h = 60.0 * (((r - g) / delta) + 4) }
        }
        if h < 0 { h += 360 }
        let s = maxC == 0 ? 0 : (delta / maxC) * 100.0
        let v = maxC * 100.0
        return HSVColor(hue: h, saturation: s, value: max(5, v))
    }

    private func jsonResponse(status: String, body: [String: Any]) -> String {
        let data = (try? JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])) ?? Data("{}".utf8)
        let json = String(data: data, encoding: .utf8) ?? "{}"
        return "HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nContent-Length: \(json.utf8.count)\r\nConnection: close\r\n\r\n\(json)"
    }
}

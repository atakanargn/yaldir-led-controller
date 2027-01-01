import Foundation
import CoreBluetooth
import Combine
#if os(macOS)
import AppKit
#endif

@MainActor
final class BLEManager: NSObject, ObservableObject {
    enum ConnectionStatus: Equatable {
        case bluetoothUnavailable(String)
        case idle
        case scanning
        case connecting(String)
        case connected(String)

        @MainActor
        var label: String {
            switch self {
            case .bluetoothUnavailable(let msg): return msg
            case .idle: return L("Bağlı değil", "Disconnected")
            case .scanning: return L("Cihaz aranıyor...", "Scanning...")
            case .connecting(let name): return "\(L("Bağlanıyor", "Connecting")): \(name)"
            case .connected(let name): return name
            }
        }

        var isConnected: Bool {
            if case .connected = self { return true }
            return false
        }
    }

    // MARK: - Published State

    @Published var status: ConnectionStatus = .idle {
        didSet {
            if status.isConnected != oldValue.isConnected { connectionChanged() }
        }
    }
    @Published var discoveredDevices: [DiscoveredLEDDevice] = []
    @Published var deviceState = LEDDeviceState()
    @Published var negotiatedMTU: Int = 20
    @Published var rssi: Int = 0
    @Published var connectedDeviceName: String = ""
    @Published var connectedMAC: String = ""
    @Published var lastRxSummary: String = ""
    @Published var packetLog: [PacketLogEntry] = []

    /// Live 20-segment virtual preview (updated by solid, segments, live FX, games, focus timers)
    @Published var liveStripPreview: [HSVColor] = Array(repeating: HSVColor(hue: 34, saturation: 48, value: 95), count: 20)

    // Control state persisted across tabs
    @Published var selectedColor: HSVColor = HSVColor(hue: 34, saturation: 48, value: 95)
    @Published var segmentColors: [HSVColor] = SegmentPreset.presets[0].colors
    @Published var segmentBrightness: Double = 100
    @Published var activeAnimationPresetID: String? = nil
    @Published var animationMode: UInt8 = 0x06
    @Published var animationDirection: UInt8 = 0x01
    @Published var animationSpeed: Double = 50
    @Published var animationBrightness: Double = 88
    @Published var animationPalette: [HSVColor] = [.cyan, .mint, .indigo]
    @Published var animationStyleIndex: Int = 0

    @Published var musicMode: UInt8 = 1
    @Published var musicBrightness: Double = 90
    @Published var musicSensitivity: Double = 70
    @Published var isMusicActive: Bool = false

    @Published var activeMode: LEDOperatingMode = .solid

    /// Broadcasts owner ID whenever a mode claims exclusive control so competing streaming loops stop cleanly.
    let modeClaimSubject = PassthroughSubject<String, Never>()

    /// Step of the engine that currently streams. Runs on every hardware ACK while connected and on a preview timer otherwise.
    private(set) var frameStep: (() -> Void)?
    private var previewTimer: Timer?
    var isPreviewTimerRunning: Bool { previewTimer != nil }

    // MARK: - Private BLE Properties

    private var centralManager: CBCentralManager!
    private var peripheralsByID: [UUID: CBPeripheral] = [:]
    private var connectedPeripheral: CBPeripheral?
    private var writeCharacteristic: CBCharacteristic?
    private var notifyCharacteristic: CBCharacteristic?

    private var sequenceNumber: UInt8 = 1
    private var isManualDisconnect = false
    private var reconnectWorkItem: DispatchWorkItem?
    private var reconnectDelay: TimeInterval = 1.5
    private var scanTimeoutWorkItem: DispatchWorkItem?
    private var rescanDelay: TimeInterval = 15
    private var rssiTimer: Timer?
    private var cancellables = Set<AnyCancellable>()
    private var isLiveFrameInFlight = false
    private var liveWatchdogWorkItem: DispatchWorkItem?

    // Throttling for smooth slider / wheel dragging
    private var lastWriteTime: Date = .distantPast
    private var pendingCommand: (payload: [UInt8], cmdId: UInt8, label: String)?
    private var throttleWorkItem: DispatchWorkItem?
    private let throttleInterval: TimeInterval = 0.085

    private let lastDeviceKey = "Yaldir.LastConnectedPeripheralUUID"

    private let serviceUUID = CBUUID(string: ZenggeProtocol.serviceUUID)
    private let writeUUID = CBUUID(string: ZenggeProtocol.writeCharUUID)
    private let notifyUUID = CBUUID(string: ZenggeProtocol.notifyCharUUID)
    private let serviceDataUUID = CBUUID(string: ZenggeProtocol.serviceDataUUID)

    override convenience init() {
        self.init(usesBluetooth: !Self.isDemo)
        #if DEBUG
        if Self.isDemo {
            negotiatedMTU = 182
            rssi = -42
            connectedDeviceName = "JACK V0.1"
            deviceState.isPowerOn = true
            selectedColor = HSVColor(hue: 186, saturation: 92, value: 96)
            status = .connected(connectedDeviceName)
        }
        #endif
    }

    /// Debug-only mode for screenshots (`-YaldirDemo <tab>`): shows a connected strip without using Bluetooth.
    static var isDemo: Bool {
        #if DEBUG
        return UserDefaults.standard.string(forKey: "YaldirDemo") != nil
        #else
        return false
        #endif
    }

    /// Tests pass `false` to avoid touching the Bluetooth permission.
    init(usesBluetooth: Bool) {
        super.init()
        if usesBluetooth {
            centralManager = CBCentralManager(delegate: self, queue: nil)
        }
        #if os(macOS)
        NotificationCenter.default.publisher(for: NSWindow.didChangeOcclusionStateNotification)
            .merge(with: NotificationCenter.default.publisher(for: NSWindow.willCloseNotification))
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.updatePreviewTimer() }
            .store(in: &cancellables)
        #endif
    }

    // MARK: - Live Frame Loop

    func startFrameLoop(_ step: @escaping () -> Void) {
        frameStep = step
        resetLiveStreamState()
        updatePreviewTimer()
        step()
    }

    func stopFrameLoop() {
        frameStep = nil
        resetLiveStreamState()
        updatePreviewTimer()
    }

    private func connectionChanged() {
        resetLiveStreamState()
        updatePreviewTimer()
        if status.isConnected {
            rescanDelay = 15
            // Restarts the ACK-paced loop of an effect that was running before the link dropped.
            frameStep?()
        }
    }

    /// The preview timer only runs while an effect is active, no strip is connected, and a window can show it.
    private func updatePreviewTimer() {
        guard frameStep != nil, !status.isConnected || Self.isDemo, isPreviewVisible else {
            previewTimer?.invalidate()
            previewTimer = nil
            return
        }
        guard previewTimer == nil else { return }
        let timer = Timer.scheduledTimer(withTimeInterval: 1.0 / 16.0, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.frameStep?() }
        }
        timer.tolerance = 0.01
        previewTimer = timer
    }

    private var isPreviewVisible: Bool {
        #if os(macOS)
        return NSApplication.shared.windows.contains { $0.canBecomeMain && $0.occlusionState.contains(.visible) }
        #else
        return true
        #endif
    }

    func claimExclusiveControl(owner: String, mode: LEDOperatingMode) {
        if activeMode != mode {
            activeMode = mode
        }
        isLiveFrameInFlight = false
        liveWatchdogWorkItem?.cancel()
        liveWatchdogWorkItem = nil
        modeClaimSubject.send(owner)
    }

    // MARK: - Discovery & Connection

    func startScanning() {
        guard centralManager.state == .poweredOn else { return }
        reconnectWorkItem?.cancel()
        isManualDisconnect = false
        if !status.isConnected {
            status = .scanning
        }
        beginTimedScan(seconds: 15)
    }

    /// Scans for a limited time. Without a connection the next attempt follows after a growing pause (15 s up to 60 s).
    private func beginTimedScan(seconds: TimeInterval) {
        scanTimeoutWorkItem?.cancel()
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: false]
        )
        let item = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let wasSearching = self.status == .scanning
            self.stopScanning()
            if wasSearching { self.scheduleRescan() }
        }
        scanTimeoutWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: item)
    }

    private func scheduleRescan() {
        guard !isManualDisconnect else { return }
        reconnectWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.startScanning()
        }
        reconnectWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + rescanDelay, execute: item)
        rescanDelay = min(60, rescanDelay * 2)
    }

    func stopScanning() {
        scanTimeoutWorkItem?.cancel()
        scanTimeoutWorkItem = nil
        centralManager.stopScan()
        if case .scanning = status {
            status = .idle
        }
    }

    func connectToSavedOrScan() {
        guard centralManager.state == .poweredOn else { return }
        if let savedStr = UserDefaults.standard.string(forKey: lastDeviceKey), let savedUUID = UUID(uuidString: savedStr) {
            let known = centralManager.retrievePeripherals(withIdentifiers: [savedUUID])
            if let peripheral = known.first {
                peripheralsByID[peripheral.identifier] = peripheral
                connect(peripheral: peripheral)
                beginTimedScan(seconds: 3.5)
                return
            }
        }
        startScanning()
    }

    func connect(deviceID: UUID) {
        guard let peripheral = peripheralsByID[deviceID] else {
            startScanning()
            return
        }
        connect(peripheral: peripheral)
    }

    private func connect(peripheral: CBPeripheral) {
        reconnectWorkItem?.cancel()
        isManualDisconnect = false
        scanTimeoutWorkItem?.cancel()
        centralManager.stopScan()

        if let existing = connectedPeripheral, existing.identifier != peripheral.identifier {
            centralManager.cancelPeripheralConnection(existing)
        }

        connectedPeripheral = peripheral
        peripheral.delegate = self
        let name = peripheral.name ?? "LED Şerit"
        status = .connecting(name)
        centralManager.connect(peripheral, options: nil)
    }

    func disconnect() {
        isManualDisconnect = true
        modeClaimSubject.send("disconnect")
        reconnectWorkItem?.cancel()
        scanTimeoutWorkItem?.cancel()
        centralManager.stopScan()
        stopRSSITimer()
        if let p = connectedPeripheral {
            centralManager.cancelPeripheralConnection(p)
        }
        connectedPeripheral = nil
        writeCharacteristic = nil
        notifyCharacteristic = nil
        status = .idle
    }

    // MARK: - LED Commands

    func setPower(_ isOn: Bool) {
        if !isOn {
            modeClaimSubject.send("power_off")
        }
        deviceState.isPowerOn = isOn
        let payload = ZenggeProtocol.powerPayload(isOn: isOn)
        sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: isOn ? "E0 01 POWER ON" : "E0 01 POWER OFF")
    }

    func togglePower() {
        setPower(!deviceState.isPowerOn)
    }

    func applySolidColor(_ color: HSVColor, throttled: Bool = true) {
        claimExclusiveControl(owner: "solid", mode: .solid)
        selectedColor = color
        isMusicActive = false
        activeAnimationPresetID = nil
        liveStripPreview = Array(repeating: color, count: 20)

        ensurePowerOnIfNeeded()
        let payload = ZenggeProtocol.solidColorPayload(color)
        if throttled {
            sendThrottled(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 03 SOLID")
        } else {
            sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 03 SOLID")
        }
    }

    func applySegmentColors(_ colors: [HSVColor]? = nil, brightness: Double? = nil, throttled: Bool = true) {
        claimExclusiveControl(owner: "segments", mode: .segments)
        if let colors = colors {
            segmentColors = colors
        }
        if let brightness = brightness {
            segmentBrightness = brightness
        }
        isMusicActive = false
        activeAnimationPresetID = nil
        liveStripPreview = segmentColors.map { $0.withValue($0.value * segmentBrightness / 100.0) }

        ensurePowerOnIfNeeded()
        let payload = ZenggeProtocol.segmentColorsPayload(segmentColors, masterBrightness: segmentBrightness)
        if throttled {
            sendThrottled(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 03 SEGMENTS")
        } else {
            sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 03 SEGMENTS")
        }
    }

    /// Closed-loop zero-backlog, zero-intermediate-allocation 20-segment stream frame.
    @discardableResult
    func streamLiveSegments(_ segments: [HSVColor], brightness: Double = 100.0, paced: Bool = false) -> Bool {
        guard status.isConnected,
              let peripheral = connectedPeripheral,
              peripheral.state == .connected,
              let writeChar = writeCharacteristic else { return false }
        if paced && isLiveFrameInFlight {
            return false
        }
        ensurePowerOnIfNeeded()

        if paced {
            isLiveFrameInFlight = true
            liveWatchdogWorkItem?.cancel()
            let watchdog = DispatchWorkItem { [weak self] in
                guard let self, self.isLiveFrameInFlight else { return }
                self.isLiveFrameInFlight = false
                self.frameStep?()
            }
            liveWatchdogWorkItem = watchdog
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16, execute: watchdog)
        }

        let seq = sequenceNumber
        sequenceNumber &+= 1
        if negotiatedMTU >= 75 {
            let packet = ZenggeProtocol.encodeLiveSegmentsPacket(segments, masterBrightness: brightness, seq: seq)
            peripheral.writeValue(packet, for: writeChar, type: .withoutResponse)
        } else {
            let payload = ZenggeProtocol.segmentColorsPayload(segments, masterBrightness: brightness)
            writeRaw(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: nil)
        }
        return true
    }

    func resetLiveStreamState() {
        isLiveFrameInFlight = false
        liveWatchdogWorkItem?.cancel()
        liveWatchdogWorkItem = nil
    }

    func applyAnimationPreset(_ preset: AnimationPreset) {
        claimExclusiveControl(owner: "animation", mode: .animation)
        activeAnimationPresetID = preset.id
        animationMode = preset.engineMode
        animationDirection = preset.defaultDirection
        animationSpeed = Double(preset.defaultSpeed)
        animationBrightness = Double(preset.defaultBrightness)
        animationPalette = preset.previewColors.filter { $0.value > 0 }
        isMusicActive = false

        ensurePowerOnIfNeeded()
        let pixels = preset.buildPixels()
        updatePreviewFromPixels(pixels, brightness: Double(preset.defaultBrightness))
        let payload = ZenggeProtocol.animationPayload(
            mode: preset.engineMode,
            direction: preset.defaultDirection,
            speed: preset.defaultSpeed,
            brightness: preset.defaultBrightness,
            pixels: pixels
        )
        sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 02 \(preset.id.uppercased())")
    }

    func updateActiveAnimation(throttled: Bool = true) {
        claimExclusiveControl(owner: "animation", mode: .animation)
        isMusicActive = false
        ensurePowerOnIfNeeded()

        let pixels: [HSVColor]
        if let presetID = activeAnimationPresetID,
           let preset = AnimationPreset.catalog.first(where: { $0.id == presetID }) {
            pixels = preset.buildPixels()
        } else {
            pixels = buildCustomAnimationPixels()
        }

        updatePreviewFromPixels(pixels, brightness: animationBrightness)
        let payload = ZenggeProtocol.animationPayload(
            mode: animationMode,
            direction: animationDirection,
            speed: Int(animationSpeed.rounded()),
            brightness: Int(animationBrightness.rounded()),
            pixels: pixels
        )
        if throttled {
            sendThrottled(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 02 ANIM")
        } else {
            sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdControl, label: "E5 02 ANIM")
        }
    }

    func applyCustomAnimation() {
        activeAnimationPresetID = nil
        updateActiveAnimation(throttled: false)
    }

    func applyMusicMode(enabled: Bool, throttled: Bool = false) {
        if !enabled {
            isMusicActive = false
            applySolidColor(selectedColor, throttled: false)
            return
        }

        claimExclusiveControl(owner: "music", mode: .music)
        isMusicActive = true
        activeAnimationPresetID = nil
        ensurePowerOnIfNeeded()

        let payload = ZenggeProtocol.musicPayload(
            enabled: true,
            mode: musicMode,
            brightness: Int(musicBrightness.rounded()),
            sensitivity: Int(musicSensitivity.rounded())
        )
        if throttled {
            sendThrottled(payload: payload, cmdId: ZenggeProtocol.cmdIdQuery, label: "E1 05 MUSIC")
        } else {
            sendImmediate(payload: payload, cmdId: ZenggeProtocol.cmdIdQuery, label: "E1 05 MUSIC")
        }
    }

    func applySavedScene(_ scene: SavedScene) {
        switch scene.kind {
        case .solid:
            if let col = scene.solidColor {
                applySolidColor(col, throttled: false)
            }
        case .segments:
            if let segs = scene.segmentColors {
                applySegmentColors(segs, brightness: scene.segmentBrightness ?? 100, throttled: false)
            }
        case .animation:
            if let pid = scene.animationPresetID,
               let preset = AnimationPreset.catalog.first(where: { $0.id == pid }) {
                applyAnimationPreset(preset)
            } else {
                animationMode = scene.animationMode ?? 0x06
                animationDirection = scene.animationDirection ?? 0x01
                animationSpeed = scene.animationSpeed ?? 50
                animationBrightness = scene.animationBrightness ?? 88
                animationPalette = scene.animationPalette ?? [.cyan, .purple]
                animationStyleIndex = scene.animationStyleIndex ?? 0
                applyCustomAnimation()
            }
        }
    }

    func captureCurrentScene(named name: String) -> SavedScene {
        switch activeMode {
        case .segments:
            return SavedScene(
                name: name,
                kind: .segments,
                segmentColors: segmentColors,
                segmentBrightness: segmentBrightness
            )
        case .animation:
            return SavedScene(
                name: name,
                kind: .animation,
                animationPresetID: activeAnimationPresetID,
                animationMode: animationMode,
                animationDirection: animationDirection,
                animationSpeed: animationSpeed,
                animationBrightness: animationBrightness,
                animationPalette: animationPalette,
                animationStyleIndex: animationStyleIndex
            )
        default:
            return SavedScene(
                name: name,
                kind: .solid,
                solidColor: selectedColor
            )
        }
    }

    func queryState() {
        sendImmediate(payload: ZenggeProtocol.stateQueryPayload(), cmdId: ZenggeProtocol.cmdIdQuery, label: "EA 81 QUERY")
    }

    func clearPacketLog() {
        packetLog.removeAll()
    }

    // MARK: - Helpers

    private func updatePreviewFromPixels(_ pixels: [HSVColor], brightness: Double) {
        guard !pixels.isEmpty else { return }
        liveStripPreview = (0..<20).map { i in
            let idx = min(pixels.count - 1, (i * pixels.count) / 20)
            let p = pixels[idx]
            return p.withValue(p.value * brightness / 100.0)
        }
    }

    private func buildCustomAnimationPixels() -> [HSVColor] {
        let stops = animationPalette.isEmpty ? [.cyan, .magenta] : animationPalette
        switch animationStyleIndex {
        case 1:
            return AnimationPreset(
                id: "custom", name: "", subtitle: "", category: "",
                engineMode: animationMode, defaultDirection: animationDirection,
                defaultSpeed: Int(animationSpeed), defaultBrightness: Int(animationBrightness),
                pixelCount: 100, previewColors: stops,
                style: .cometTail(head: stops.first ?? .cyan, tail: stops.last ?? .blue, activeCount: 34)
            ).buildPixels()
        case 2:
            return AnimationPreset(
                id: "custom", name: "", subtitle: "", category: "",
                engineMode: animationMode, defaultDirection: animationDirection,
                defaultSpeed: Int(animationSpeed), defaultBrightness: Int(animationBrightness),
                pixelCount: 84, previewColors: stops,
                style: .chaseBlocks(stops, gapCount: 2)
            ).buildPixels()
        case 3:
            return AnimationPreset(
                id: "custom", name: "", subtitle: "", category: "",
                engineMode: animationMode, defaultDirection: animationDirection,
                defaultSpeed: Int(animationSpeed), defaultBrightness: Int(animationBrightness),
                pixelCount: 100, previewColors: stops,
                style: .rainbowFull
            ).buildPixels()
        default:
            var looped = stops
            if let first = stops.first, stops.count >= 2 {
                looped.append(first)
            }
            return AnimationPreset(
                id: "custom", name: "", subtitle: "", category: "",
                engineMode: animationMode, defaultDirection: animationDirection,
                defaultSpeed: Int(animationSpeed), defaultBrightness: Int(animationBrightness),
                pixelCount: 100, previewColors: stops,
                style: .smoothGradient(looped)
            ).buildPixels()
        }
    }

    private func ensurePowerOnIfNeeded() {
        if !deviceState.isPowerOn {
            deviceState.isPowerOn = true
            let onPayload = ZenggeProtocol.powerPayload(isOn: true)
            writeRaw(payload: onPayload, cmdId: ZenggeProtocol.cmdIdControl, label: "E0 01 AUTO-ON")
        }
    }

    private func sendThrottled(payload: [UInt8], cmdId: UInt8, label: String) {
        let now = Date()
        if now.timeIntervalSince(lastWriteTime) >= throttleInterval {
            throttleWorkItem?.cancel()
            pendingCommand = nil
            lastWriteTime = now
            writeRaw(payload: payload, cmdId: cmdId, label: label)
        } else {
            pendingCommand = (payload, cmdId, label)
            throttleWorkItem?.cancel()
            let delay = max(0.01, throttleInterval - now.timeIntervalSince(lastWriteTime))
            let item = DispatchWorkItem { [weak self] in
                guard let self, let pending = self.pendingCommand else { return }
                self.pendingCommand = nil
                self.lastWriteTime = Date()
                self.writeRaw(payload: pending.payload, cmdId: pending.cmdId, label: pending.label)
            }
            throttleWorkItem = item
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    private func sendImmediate(payload: [UInt8], cmdId: UInt8, label: String) {
        throttleWorkItem?.cancel()
        pendingCommand = nil
        lastWriteTime = Date()
        writeRaw(payload: payload, cmdId: cmdId, label: label)
    }

    private func writeRaw(payload: [UInt8], cmdId: UInt8, label: String?) {
        guard let peripheral = connectedPeripheral,
              peripheral.state == .connected,
              let writeChar = writeCharacteristic else { return }

        let currentMTU = peripheral.maximumWriteValueLength(for: .withoutResponse)
        if currentMTU > negotiatedMTU {
            negotiatedMTU = currentMTU
        }
        let effectiveMTU = max(20, min(negotiatedMTU, 255))
        let seq = sequenceNumber
        sequenceNumber &+= 1

        let frames = ZenggeProtocol.wrapTransportV0(
            payload: payload,
            seq: seq,
            cmdId: cmdId,
            mtu: effectiveMTU
        )

        if let label {
            appendLog(direction: .tx, label: label, bytes: payload)
        }

        if frames.count == 1 {
            peripheral.writeValue(frames[0], for: writeChar, type: .withoutResponse)
        } else {
            for (idx, frame) in frames.enumerated() {
                if idx == 0 {
                    peripheral.writeValue(frame, for: writeChar, type: .withoutResponse)
                } else {
                    let delay = Double(idx) * 0.012
                    DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak peripheral, weak writeChar] in
                        guard let p = peripheral, p.state == .connected, let wc = writeChar else { return }
                        p.writeValue(frame, for: wc, type: .withoutResponse)
                    }
                }
            }
        }
    }

    private func appendLog(direction: PacketLogEntry.Direction, label: String, bytes: [UInt8]) {
        let preview = bytes.prefix(16).map { String(format: "%02x", $0) }.joined(separator: " ") + (bytes.count > 16 ? " ..." : "")
        let entry = PacketLogEntry(timestamp: Date(), direction: direction, label: label, byteCount: bytes.count, hexPreview: preview)
        packetLog.insert(entry, at: 0)
        if packetLog.count > 25 {
            packetLog.removeLast(packetLog.count - 25)
        }
    }

    private func scheduleReconnect() {
        guard !isManualDisconnect, centralManager.state == .poweredOn else { return }
        reconnectWorkItem?.cancel()
        let item = DispatchWorkItem { [weak self] in
            self?.connectToSavedOrScan()
        }
        reconnectWorkItem = item
        DispatchQueue.main.asyncAfter(deadline: .now() + reconnectDelay, execute: item)
        reconnectDelay = min(5.0, reconnectDelay * 1.5)
    }

    private func startRSSITimer() {
        stopRSSITimer()
        let timer = Timer.scheduledTimer(withTimeInterval: 12.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.connectedPeripheral?.readRSSI()
            }
        }
        timer.tolerance = 3.0
        rssiTimer = timer
    }

    private func stopRSSITimer() {
        rssiTimer?.invalidate()
        rssiTimer = nil
    }

    private func isZenggeCandidate(name: String?, advertisementData: [String: Any]) -> Bool {
        if let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
           serviceData[serviceDataUUID] != nil {
            return true
        }
        if let serviceUUIDs = advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID],
           serviceUUIDs.contains(serviceUUID) {
            return true
        }
        if let mfg = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data, mfg.count >= 2 {
            if (mfg[0] == 0x00 && mfg[1] == 0x5A) || (mfg[0] == 0x5A && mfg[1] == 0x00) {
                return true
            }
        }
        if let n = name?.uppercased() {
            let prefixes = ["JACK", "LEDNETWF", "IOTBT", "ZG-", "ZENGGE", "QHM"]
            if prefixes.contains(where: { n.hasPrefix($0) }) {
                return true
            }
        }
        return false
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {
    nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            switch central.state {
            case .poweredOn:
                connectToSavedOrScan()
            case .poweredOff:
                status = .bluetoothUnavailable("Bluetooth kapalı")
            case .unauthorized:
                status = .bluetoothUnavailable("Bluetooth izni gerekli")
            case .unsupported:
                status = .bluetoothUnavailable("Bluetooth desteklenmiyor")
            default:
                status = .bluetoothUnavailable("Bluetooth hazırlanıyor...")
            }
        }
    }

    nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String)
        let rssiVal = RSSI.intValue

        Task { @MainActor in
            guard isZenggeCandidate(name: name, advertisementData: advertisementData) else { return }

            peripheralsByID[peripheral.identifier] = peripheral

            var parsedInfo: ZenggeProtocol.ServiceDataInfo?
            if let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data],
               let raw5A00 = serviceData[serviceDataUUID] {
                parsedInfo = ZenggeProtocol.parseServiceData(raw5A00)
            }

            let device = DiscoveredLEDDevice(
                id: peripheral.identifier,
                name: name ?? "Zengge LED",
                macAddress: parsedInfo?.macAddress,
                rssi: rssiVal,
                productId: parsedInfo?.productId,
                firmwareVersion: parsedInfo?.firmwareVersion,
                lastSeen: Date()
            )

            if let idx = discoveredDevices.firstIndex(where: { $0.id == device.id }) {
                discoveredDevices[idx] = device
            } else {
                discoveredDevices.append(device)
            }

            if !status.isConnected, case .scanning = status {
                let savedStr = UserDefaults.standard.string(forKey: lastDeviceKey)
                if peripheral.identifier.uuidString == savedStr || parsedInfo?.productId == 0x004C || (name?.hasPrefix("JACK") == true) {
                    if let mac = parsedInfo?.macAddress {
                        connectedMAC = mac
                    }
                    connect(peripheral: peripheral)
                }
            }
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            reconnectDelay = 1.5
            connectedPeripheral = peripheral
            connectedDeviceName = peripheral.name ?? "JACK V0.1"
            UserDefaults.standard.set(peripheral.identifier.uuidString, forKey: lastDeviceKey)
            negotiatedMTU = peripheral.maximumWriteValueLength(for: .withoutResponse)
            peripheral.discoverServices([serviceUUID])
            peripheral.readRSSI()
            startRSSITimer()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            status = .idle
            scheduleReconnect()
        }
    }

    nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            stopRSSITimer()
            writeCharacteristic = nil
            notifyCharacteristic = nil
            status = .idle
            if !isManualDisconnect {
                scheduleReconnect()
            }
        }
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {
    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        Task { @MainActor in
            guard error == nil, let services = peripheral.services else { return }
            for service in services where service.uuid == serviceUUID {
                peripheral.discoverCharacteristics([writeUUID, notifyUUID], for: service)
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        Task { @MainActor in
            guard error == nil, let chars = service.characteristics else { return }
            for c in chars {
                if c.uuid == writeUUID {
                    writeCharacteristic = c
                } else if c.uuid == notifyUUID {
                    notifyCharacteristic = c
                    peripheral.setNotifyValue(true, for: c)
                }
            }
            if writeCharacteristic != nil {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [weak self, weak peripheral] in
                    guard let self, let p = peripheral, p.state == .connected else { return }
                    self.negotiatedMTU = p.maximumWriteValueLength(for: .withoutResponse)
                    self.status = .connected(self.connectedDeviceName)
                    self.queryState()
                }
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let value = characteristic.value else { return }
        Task { @MainActor in
            guard let parsed = ZenggeProtocol.unwrapNotification(value) else { return }

            let isStreaming = (activeMode == .liveFX || activeMode == .game || activeMode == .smart || (activeMode == .music && !isMusicActive))
            if isStreaming && isLiveFrameInFlight {
                isLiveFrameInFlight = false
                liveWatchdogWorkItem?.cancel()
                liveWatchdogWorkItem = nil
                frameStep?()
            }

            if let state = ZenggeProtocol.parseEA81State(parsed.payload) {
                if isStreaming {
                    if deviceState.isPowerOn != state.isPowerOn {
                        deviceState.isPowerOn = state.isPowerOn
                    }
                    return
                }
                if deviceState != state {
                    deviceState = state
                }
                let musicNow = (state.rawModeByte == 0x62)
                if isMusicActive != musicNow {
                    isMusicActive = musicNow
                }
                let summary = String(
                    format: "PID 0x%04X · %d LED · Mod 0x%02X",
                    state.productId, state.ledCount, state.rawModeByte
                )
                if lastRxSummary != summary {
                    lastRxSummary = summary
                }
                appendLog(
                    direction: .rx,
                    label: String(format: "0x%02X EA 81", parsed.cmdId),
                    bytes: parsed.payload
                )
            }
        }
    }

    nonisolated func peripheral(_ peripheral: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard error == nil else { return }
        Task { @MainActor in
            self.rssi = RSSI.intValue
        }
    }
}

#!/usr/bin/env swift
import Foundation
import CoreBluetooth

struct ScannedDevice: Codable {
    let id: String
    let name: String
    let rssi: Int
    let isConnectable: Bool
    let serviceUUIDs: [String]
    let manufacturerDataHex: String?
    let serviceDataHex: [String: String]
}

struct CharacteristicReport: Codable {
    let uuid: String
    let properties: [String]
}

struct ServiceReport: Codable {
    let uuid: String
    let characteristics: [CharacteristicReport]
}

struct NotificationSample: Codable {
    let characteristicUUID: String
    let byteCount: Int
    let hex: String
}

struct InspectReport: Codable {
    let id: String
    let name: String
    let initialMTUWithoutResponse: Int
    let settledMTUWithoutResponse: Int
    let settledMTUWithResponse: Int
    let services: [ServiceReport]
    let notifications: [NotificationSample]
}

func hexString(_ data: Data) -> String {
    data.map { String(format: "%02x", $0) }.joined()
}

func propertyNames(_ props: CBCharacteristicProperties) -> [String] {
    var out: [String] = []
    if props.contains(.broadcast) { out.append("broadcast") }
    if props.contains(.read) { out.append("read") }
    if props.contains(.writeWithoutResponse) { out.append("writeWithoutResponse") }
    if props.contains(.write) { out.append("write") }
    if props.contains(.notify) { out.append("notify") }
    if props.contains(.indicate) { out.append("indicate") }
    if props.contains(.authenticatedSignedWrites) { out.append("signedWrite") }
    return out
}

func writeJSON<T: Encodable>(_ value: T, to path: String) {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
    do {
        let data = try encoder.encode(value)
        try data.write(to: URL(fileURLWithPath: path))
        print("OK: wrote \(path)")
    } catch {
        fputs("ERROR: failed writing \(path): \(error)\n", stderr)
        exit(1)
    }
}

final class BLERunner: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum Mode {
        case scan
        case inspect(UUID)
    }

    let mode: Mode
    let duration: TimeInterval
    let outputPath: String

    var cm: CBCentralManager!
    var devices: [String: ScannedDevice] = [:]

    var targetPeripheral: CBPeripheral?
    var initialMTU: Int = 0
    var serviceReports: [String: [CharacteristicReport]] = [:]
    var pendingServiceCount: Int = 0
    var notifications: [NotificationSample] = []
    var finished = false

    init(mode: Mode, duration: TimeInterval, outputPath: String) {
        self.mode = mode
        self.duration = duration
        self.outputPath = outputPath
        super.init()
        self.cm = CBCentralManager(delegate: self, queue: nil)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else {
            if central.state == .unauthorized || central.state == .poweredOff || central.state == .unsupported {
                fputs("ERROR: CoreBluetooth state = \(central.state.rawValue)\n", stderr)
                exit(1)
            }
            return
        }

        switch mode {
        case .scan:
            central.scanForPeripherals(withServices: nil, options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                self?.finishScan()
            }
        case .inspect(let uuid):
            let known = central.retrievePeripherals(withIdentifiers: [uuid])
            if let p = known.first {
                targetPeripheral = p
                p.delegate = self
                central.connect(p, options: nil)
            } else {
                central.scanForPeripherals(withServices: nil, options: nil)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
                self?.finishInspect()
            }
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier.uuidString
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "(unnamed)"
        let connectable = (advertisementData[CBAdvertisementDataIsConnectable] as? NSNumber)?.boolValue ?? false
        let svcUUIDs = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID])?.map { $0.uuidString } ?? []
        let mfgHex = (advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data).map(hexString)
        var svcDataHex: [String: String] = [:]
        if let rawSvc = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data] {
            for (k, v) in rawSvc {
                svcDataHex[k.uuidString] = hexString(v)
            }
        }

        switch mode {
        case .scan:
            devices[id] = ScannedDevice(
                id: id,
                name: name,
                rssi: RSSI.intValue,
                isConnectable: connectable,
                serviceUUIDs: svcUUIDs,
                manufacturerDataHex: mfgHex,
                serviceDataHex: svcDataHex
            )
        case .inspect(let uuid):
            if peripheral.identifier == uuid && targetPeripheral == nil {
                central.stopScan()
                targetPeripheral = peripheral
                peripheral.delegate = self
                central.connect(peripheral, options: nil)
            }
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        initialMTU = peripheral.maximumWriteValueLength(for: .withoutResponse)
        peripheral.discoverServices(nil)
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        fputs("ERROR: failed to connect: \(error?.localizedDescription ?? "unknown")\n", stderr)
        exit(1)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil, let svcs = peripheral.services else { return }
        pendingServiceCount = svcs.count
        for svc in svcs {
            serviceReports[svc.uuid.uuidString] = []
            peripheral.discoverCharacteristics(nil, for: svc)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        if let chars = service.characteristics {
            var list: [CharacteristicReport] = []
            for c in chars {
                list.append(CharacteristicReport(uuid: c.uuid.uuidString, properties: propertyNames(c.properties)))
                if c.properties.contains(.notify) || c.properties.contains(.indicate) {
                    peripheral.setNotifyValue(true, for: c)
                }
            }
            serviceReports[service.uuid.uuidString] = list
        }
        pendingServiceCount = max(0, pendingServiceCount - 1)
        if pendingServiceCount == 0 {
            // Wait 0.6s for ATT MTU negotiation and any initial state notifications.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                self?.finishInspect()
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, let val = characteristic.value else { return }
        notifications.append(NotificationSample(
            characteristicUUID: characteristic.uuid.uuidString,
            byteCount: val.count,
            hex: hexString(val)
        ))
    }

    private func finishScan() {
        guard !finished else { return }
        finished = true
        cm.stopScan()
        let sorted = devices.values.sorted { $0.rssi > $1.rssi }
        writeJSON(sorted, to: outputPath)
        print("Found \(sorted.count) BLE devices.")
        exit(0)
    }

    private func finishInspect() {
        guard !finished else { return }
        finished = true
        cm.stopScan()
        guard let p = targetPeripheral else {
            fputs("ERROR: target peripheral not found within \(duration)s\n", stderr)
            exit(1)
        }
        let services = serviceReports.keys.sorted().map { uuid in
            ServiceReport(uuid: uuid, characteristics: serviceReports[uuid] ?? [])
        }
        let report = InspectReport(
            id: p.identifier.uuidString,
            name: p.name ?? "(unnamed)",
            initialMTUWithoutResponse: initialMTU,
            settledMTUWithoutResponse: p.maximumWriteValueLength(for: .withoutResponse),
            settledMTUWithResponse: p.maximumWriteValueLength(for: .withResponse),
            services: services,
            notifications: notifications
        )
        cm.cancelPeripheralConnection(p)
        writeJSON(report, to: outputPath)
        print("Inspected \(report.name): \(services.count) services, settled MTU=\(report.settledMTUWithoutResponse)B.")
        exit(0)
    }
}

func usage() -> Never {
    fputs("""
    Usage:
      ble_scan.swift --scan [--seconds N] --output <file.json>
      ble_scan.swift --inspect <PERIPHERAL_UUID> [--seconds N] --output <file.json>
    \n
    """, stderr)
    exit(1)
}

let args = Array(CommandLine.arguments.dropFirst())
var mode: BLERunner.Mode?
var seconds: TimeInterval = 6.0
var outputPath: String?

var i = 0
while i < args.count {
    switch args[i] {
    case "--scan":
        mode = .scan
    case "--inspect":
        guard i + 1 < args.count, let uuid = UUID(uuidString: args[i + 1]) else { usage() }
        mode = .inspect(uuid)
        i += 1
    case "--seconds":
        guard i + 1 < args.count, let s = Double(args[i + 1]), s > 0 else { usage() }
        seconds = s
        i += 1
    case "--output":
        guard i + 1 < args.count else { usage() }
        outputPath = args[i + 1]
        i += 1
    default:
        usage()
    }
    i += 1
}

guard let finalMode = mode, let finalOutput = outputPath else { usage() }
let runner = BLERunner(mode: finalMode, duration: seconds, outputPath: finalOutput)
withExtendedLifetime(runner) {
    RunLoop.main.run()
}

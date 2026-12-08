// WiFiMenuHelper: reports Wi-Fi state as JSON for the Alfred "Menus: Wi-Fi" workflow.
//
// macOS redacts SSIDs for processes without Location Services access, and only
// an app bundle with a location usage description can be granted it. This is
// that bundle. Run it through LaunchServices so it is its own responsible
// process (and gets its own permission prompt):
//
//   open -W -g -n -a WiFiMenuHelper.app --args <cached|scan> <out.json>
//
// cached: the system's recent scan results (fast); scan: a fresh scan (~2-4s).
// Output: {"authorized", "interface", "power", "current", "networks": [{"ssid",
// "rssi", "secure"}]}, networks de-duplicated by SSID and sorted by signal.
import CoreLocation
import CoreWLAN
import Foundation

final class Authorizer: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var done = false

    // Ask once if undetermined, waiting for the user's answer (bounded).
    func authorized(timeout: TimeInterval = 60) -> Bool {
        manager.delegate = self
        if manager.authorizationStatus == .notDetermined {
            manager.requestWhenInUseAuthorization()
            let deadline = Date().addingTimeInterval(timeout)
            while !done && manager.authorizationStatus == .notDetermined && Date() < deadline {
                RunLoop.current.run(mode: .default, before: Date().addingTimeInterval(0.2))
            }
        }
        return [.authorizedAlways, .authorized].contains(manager.authorizationStatus)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if manager.authorizationStatus != .notDetermined { done = true }
    }
}

let args = CommandLine.arguments
let mode = args.count > 1 ? args[1] : "cached"
let outPath = args.count > 2 ? args[2] : nil

var result: [String: Any] = ["authorized": false, "power": false, "networks": [[String: Any]]()]
let authorizer = Authorizer()  // keep alive: CLLocationManager holds its delegate weakly
let authorized = authorizer.authorized()
result["authorized"] = authorized

if let iface = CWWiFiClient.shared().interface() {
    result["interface"] = iface.interfaceName ?? ""
    result["power"] = iface.powerOn()
    if let ssid = iface.ssid() { result["current"] = ssid }

    var networks: Set<CWNetwork> = []
    if iface.powerOn() {
        if mode == "scan" {
            networks = (try? iface.scanForNetworks(withSSID: nil)) ?? []
        } else {
            networks = iface.cachedScanResults() ?? []
            if networks.isEmpty { networks = (try? iface.scanForNetworks(withSSID: nil)) ?? [] }
        }
    }
    var best: [String: CWNetwork] = [:]
    for n in networks {
        guard let ssid = n.ssid, !ssid.isEmpty else { continue }
        if let seen = best[ssid], seen.rssiValue >= n.rssiValue { continue }
        best[ssid] = n
    }
    result["networks"] = best.values.sorted { $0.rssiValue > $1.rssiValue }.map { n -> [String: Any] in
        ["ssid": n.ssid ?? "", "rssi": n.rssiValue, "secure": !n.supportsSecurity(.none)]
    }
}

let data = try! JSONSerialization.data(withJSONObject: result, options: [.sortedKeys])
if let outPath {
    try! data.write(to: URL(fileURLWithPath: outPath), options: .atomic)
} else {
    FileHandle.standardOutput.write(data)
}

// HeroControl: Live Thermal, CPU/GPU DVFS Profile, and Wi-Fi Control Center
// for Samsung Galaxy S7 (herolte) running iOS 16.7.16 on XNU.
// Talks directly to /dev/herolte_ctl and /private/var/herolte/queue/wifi.txt.
import UIKit
import Foundation

struct HerolteTelemetry {
    var socMax: Int = -1000
    var bigC: Int = -1000
    var littleC: Int = -1000
    var gpuC: Int = -1000
    var ispC: Int = -1000
    var batDc: Int = -10000
    var cpuMhz: Int = 0
    var cpuHighMhz: Int = 0
    var cpuState: String = "-"
    var gpuMhz: Int = 0
    var hotC: Int = 65
    var coolC: Int = 56
    var idleMs: Int = 2500
    var profile: String = "balanced"
    var screen: String = "on"
    var throttled: Bool = false
    var idleLow: Bool = false
    var dvfsDrops: UInt64 = 0
    var driverPresent: Bool = false
}

final class ControlBridge {
    static let shared = ControlBridge()
    private let ctlPath = "/dev/herolte_ctl"
    private let wifiCurrentPath = "/private/var/herolte/wifi/network.txt"
    private let wifiQueuePath = "/private/var/herolte/queue/wifi.txt"
    private let queueStatusPath = "/private/var/herolte/queue/status.txt"

    func readTelemetry() -> HerolteTelemetry {
        var t = HerolteTelemetry()
        let fd = open(ctlPath, O_RDONLY)
        if fd < 0 { return t }
        defer { close(fd) }
        var buf = [UInt8](repeating: 0, count: 1024)
        let n = pread(fd, &buf, buf.count - 1, 0)
        if n <= 0 { return t }
        t.driverPresent = true
        let text = String(bytes: buf.prefix(n), encoding: .utf8) ?? ""
        for line in text.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let k = parts[0], v = parts[1]
            switch k {
            case "SOC_MAX": t.socMax = Int(v) ?? t.socMax
            case "BIG_C": t.bigC = Int(v) ?? t.bigC
            case "LITTLE_C": t.littleC = Int(v) ?? t.littleC
            case "GPU_C": t.gpuC = Int(v) ?? t.gpuC
            case "ISP_C": t.ispC = Int(v) ?? t.ispC
            case "BAT_DC": t.batDc = Int(v) ?? t.batDc
            case "CPU_MHZ": t.cpuMhz = Int(v) ?? 0
            case "CPU_HIGH_MHZ": t.cpuHighMhz = Int(v) ?? 0
            case "CPU_STATE": t.cpuState = v
            case "GPU_MHZ": t.gpuMhz = Int(v) ?? 0
            case "HOT_C": t.hotC = Int(v) ?? t.hotC
            case "COOL_C": t.coolC = Int(v) ?? t.coolC
            case "IDLE_MS": t.idleMs = Int(v) ?? t.idleMs
            case "PROFILE": t.profile = v
            case "SCREEN": t.screen = v
            case "THROTTLED": t.throttled = (v == "1")
            case "IDLE_LOW": t.idleLow = (v == "1")
            case "DVFS_DROPS": t.dvfsDrops = UInt64(v) ?? 0
            default: break
            }
        }
        return t
    }

    func setProfile(_ profile: String) -> Bool {
        let fd = open(ctlPath, O_WRONLY)
        if fd < 0 { return false }
        defer { close(fd) }
        let payload = "profile=\(profile)\n"
        let bytes = Array(payload.utf8)
        let written = bytes.withUnsafeBytes { raw in
            write(fd, raw.baseAddress, bytes.count)
        }
        return written == bytes.count
    }

    func currentSsid() -> String {
        guard let text = try? String(contentsOfFile: wifiCurrentPath, encoding: .utf8) else {
            return "Tanimlanmamis"
        }
        let first = text.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let trimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Tanimlanmamis" : trimmed
    }

    func queueWifi(ssid: String, password: String, completion: @escaping (String) -> Void) {
        try? FileManager.default.removeItem(atPath: queueStatusPath)
        let content = "\(ssid)\n\(password)\n"
        do {
            try content.write(toFile: wifiQueuePath, atomically: true, encoding: .utf8)
        } catch {
            completion("Kayit hatasi: \(error.localizedDescription)")
            return
        }
        pollStatus(attemptsLeft: 20, completion: completion)
    }

    private func pollStatus(attemptsLeft: Int, completion: @escaping (String) -> Void) {
        if let status = try? String(contentsOfFile: queueStatusPath, encoding: .utf8) {
            let clean = status.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                completion(clean)
                return
            }
        }
        if attemptsLeft <= 0 {
            completion("Wi-Fi kuyruga alindi (hero-run yaniti bekleniyor).")
            return
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.pollStatus(attemptsLeft: attemptsLeft - 1, completion: completion)
        }
    }
}

final class ControlViewController: UITableViewController {
    private var t = HerolteTelemetry()
    private var timer: Timer?

    private let profiles: [(id: String, title: String, desc: String)] = [
        ("cool", "Buz Gibi (Cool)", "1.2 sn bosta 728 MHz, 55 C termal sinir"),
        ("balanced", "Dengeli (Balanced)", "2.5 sn bosta 728 MHz, 65 C termal sinir"),
        ("perf", "Performans (Perf)", "Ekran acikken tam hiz, 75 C termal sinir")
    ]

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HeroControl"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        refreshNow()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            self?.refreshNow()
        }
    }

    deinit {
        timer?.invalidate()
    }

    private func refreshNow() {
        t = ControlBridge.shared.readTelemetry()
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 3 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "Canli Donanim & Isi"
        case 1: return "Guc & Sogutma Profili"
        default: return "Wi-Fi (BCM4359)"
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 4
        case 1: return profiles.count
        default: return 2
        }
    }

    private func fmtTemp(_ c: Int) -> String {
        (c > -100 && c < 200) ? "\(c) C" : "-"
    }

    private func tempColor(_ c: Int) -> UIColor {
        if c < 0 { return .secondaryLabel }
        if c < 50 { return .systemGreen }
        if c < 62 { return .systemOrange }
        return .systemRed
    }

    override func tableView(_ tableView: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "cell", for: ip)
        var cfg = UIListContentConfiguration.subtitleCell()
        cell.accessoryType = .none
        cell.selectionStyle = .default

        if ip.section == 0 {
            cell.selectionStyle = .none
            if ip.row == 0 {
                let badge = t.driverPresent ? (t.socMax >= 62 ? "SICAK" : (t.socMax >= 50 ? "ILIK" : "SERIN")) : "SURUCU YOK"
                cfg.text = "SoC Tepe: \(fmtTemp(t.socMax))  [\(badge)]"
                cfg.secondaryText = t.throttled ? "Termal koruma aktif" : (t.idleLow ? "Bosta dusuk voltaj (728 MHz)" : "Normal calisma")
                cfg.textProperties.color = tempColor(t.socMax)
            } else if ip.row == 1 {
                let batStr = t.batDc > -5000 ? String(format: "%.1f C", Double(t.batDc) / 10.0) : "-"
                cfg.text = "Big: \(fmtTemp(t.bigC)) · Little: \(fmtTemp(t.littleC))"
                cfg.secondaryText = "GPU: \(fmtTemp(t.gpuC)) · ISP: \(fmtTemp(t.ispC)) · Pil: \(batStr)"
            } else if ip.row == 2 {
                cfg.text = "Mongoose CPU: \(t.cpuMhz) MHz (\(t.cpuState))"
                cfg.secondaryText = "Tavan: \(t.cpuHighMhz) MHz · DVFS dusus sayisi: \(t.dvfsDrops)"
            } else {
                cfg.text = "Mali-T880 GPU: \(t.gpuMhz) MHz"
                cfg.secondaryText = "Limit: \(t.hotC) C (toparlanma < \(t.coolC) C) · Bosta: \(t.idleMs) ms"
            }
        } else if ip.section == 1 {
            let p = profiles[ip.row]
            cfg.text = p.title
            cfg.secondaryText = p.desc
            if t.profile == p.id {
                cell.accessoryType = .checkmark
            }
        } else {
            if ip.row == 0 {
                cell.selectionStyle = .none
                cfg.text = "Kayitli Wi-Fi Agi"
                cfg.secondaryText = ControlBridge.shared.currentSsid()
            } else {
                cfg.text = "Wi-Fi Agini Degistir"
                cfg.secondaryText = "Yeni SSID ve WPA2 sifresi kaydet"
                cfg.textProperties.color = .systemBlue
                cell.accessoryType = .disclosureIndicator
            }
        }

        cell.contentConfiguration = cfg
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt ip: IndexPath) {
        tableView.deselectRow(at: ip, animated: true)
        if ip.section == 1 {
            let p = profiles[ip.row]
            let ok = ControlBridge.shared.setProfile(p.id)
            refreshNow()
            if !ok {
                showAlert(title: "Uyari", message: "/dev/herolte_ctl acilamadi (yama 0334 gerektirir).")
            }
        } else if ip.section == 2 && ip.row == 1 {
            promptWifi()
        }
    }

    private func promptWifi() {
        let a = UIAlertController(title: "Wi-Fi Agi (WPA2)", message: "Kaydedilen ag bir sonraki acilista otomatik baglanir.", preferredStyle: .alert)
        a.addTextField {
            $0.placeholder = "Ag adi (SSID)"
            $0.text = ControlBridge.shared.currentSsid() == "Tanimlanmamis" ? "" : ControlBridge.shared.currentSsid()
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
        }
        a.addTextField {
            $0.placeholder = "WPA2 sifresi"
            $0.isSecureTextEntry = true
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
        }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Kaydet", style: .default) { _ in
            let ssid = (a.textFields?[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let pass = (a.textFields?[1].text ?? "").trimmingCharacters(in: .newlines)
            guard !ssid.isEmpty else {
                self.showAlert(title: "Hata", message: "SSID bos olamaz.")
                return
            }
            ControlBridge.shared.queueWifi(ssid: ssid, password: pass) { msg in
                self.tableView.reloadData()
                self.showAlert(title: "Wi-Fi", message: msg)
            }
        })
        present(a, animated: true)
    }

    private func showAlert(title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication,
                     didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        let nav = UINavigationController(rootViewController: ControlViewController(style: .insetGrouped))
        nav.navigationBar.prefersLargeTitles = true
        w.rootViewController = nav
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

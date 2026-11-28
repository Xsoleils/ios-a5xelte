import UIKit
import Foundation

private let kCtlPath = "/dev/herolte_ctl"
private let kDropDir = "/private/var/herolte"
private let kQueueDir = kDropDir + "/queue"
private let kWifiPath = kDropDir + "/wifi/network.txt"
private let kStatusPath = kQueueDir + "/status.txt"
private let kWifiQueuePath = kQueueDir + "/wifi.txt"
private let kPowerQueuePath = kQueueDir + "/power.txt"
private let kPrefsQueuePath = kQueueDir + "/prefs.txt"
private let kWallpaperPath = kDropDir + "/wallpaper.png"
private let kWallpaperOffPath = kDropDir + "/wallpaper.off"
private let kCrashLogPath = kDropDir + "/last-crashes.log"

struct HerolteTelemetry {
    var socMax = 0
    var bigC = 0
    var littleC = 0
    var gpuC = 0
    var batDC = 0
    var cpuMHz = 0
    var cpuHighMHz = 0
    var gpuMHz = 0
    var hotC = 0
    var coolC = 0
    var idleMs = 0
    var dvfsDrops = 0
    var profile = "?"
    var cpuState = "?"
    var rebootMode = "normal"
    var available = false
}

enum ControlBridge {
    /// Read a character device or file with a single bounded pread() call.
    /// IMPORTANT: Never use String(contentsOfFile:) on /dev/herolte_ctl; its read()
    /// does not advance uio_offset, which would spin until OOM.
    private static func readBounded(_ path: String, maxBytes: Int = 2048, fromTail: Bool = false) -> String? {
        let fd = open(path, O_RDONLY)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var offset: off_t = 0
        if fromTail {
            var st = stat()
            if fstat(fd, &st) == 0 && st.st_size > Int64(maxBytes) {
                offset = off_t(st.st_size - Int64(maxBytes))
            }
        }
        var buf = [UInt8](repeating: 0, count: maxBytes)
        let n = pread(fd, &buf, buf.count - 1, offset)
        guard n > 0 else { return "" }
        return String(bytes: buf.prefix(n), encoding: .utf8) ?? ""
    }

    static func readTelemetry() -> HerolteTelemetry {
        var t = HerolteTelemetry()
        guard let raw = readBounded(kCtlPath, maxBytes: 1024), !raw.isEmpty else {
            return t
        }
        t.available = true
        for line in raw.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let k = String(parts[0])
            let v = String(parts[1])
            switch k {
            case "SOC_MAX": t.socMax = Int(v) ?? 0
            case "BIG_C": t.bigC = Int(v) ?? 0
            case "LITTLE_C": t.littleC = Int(v) ?? 0
            case "GPU_C": t.gpuC = Int(v) ?? 0
            case "BAT_DC": t.batDC = Int(v) ?? 0
            case "CPU_MHZ": t.cpuMHz = Int(v) ?? 0
            case "CPU_HIGH_MHZ": t.cpuHighMHz = Int(v) ?? 0
            case "GPU_MHZ": t.gpuMHz = Int(v) ?? 0
            case "HOT_C": t.hotC = Int(v) ?? 0
            case "COOL_C": t.coolC = Int(v) ?? 0
            case "IDLE_MS": t.idleMs = Int(v) ?? 0
            case "DVFS_DROPS": t.dvfsDrops = Int(v) ?? 0
            case "PROFILE": t.profile = v
            case "CPU_STATE": t.cpuState = v
            case "REBOOT_MODE": t.rebootMode = v
            default: break
            }
        }
        return t
    }

    @discardableResult
    static func writeCtl(_ cmd: String) -> Bool {
        let fd = open(kCtlPath, O_WRONLY)
        guard fd >= 0 else { return false }
        defer { close(fd) }
        let bytes = Array((cmd + "\n").utf8)
        return bytes.withUnsafeBytes { ptr -> Bool in
            guard let base = ptr.baseAddress else { return false }
            return write(fd, base, bytes.count) > 0
        }
    }

    static func queuePower(_ cmd: String) -> String {
        let fm = FileManager.default
        do {
            try fm.createDirectory(atPath: kQueueDir, withIntermediateDirectories: true)
            try Data("\(cmd)\n".utf8).write(to: URL(fileURLWithPath: kPowerQueuePath), options: .atomic)
            switch cmd {
            case "poweroff": return "Kapatma komutu kuyruga alindi (1-2 saniye icinde kapanir)."
            case "recovery": return "TWRP Recovery modunda yeniden baslatiliyor..."
            default: return "Yeniden baslatma komutu kuyruga alindi..."
            }
        } catch {
            if writeCtl("power_now=\(cmd)") {
                return "Cekirdek guc komutu gonderildi."
            }
            return "Guc komutu yazilamadi: \(error.localizedDescription)"
        }
    }

    static func queueReduceTransparency(_ enabled: Bool) -> String {
        do {
            try FileManager.default.createDirectory(atPath: kQueueDir, withIntermediateDirectories: true)
            try Data("reduce_transparency=\(enabled ? "1" : "0")\n".utf8).write(
                to: URL(fileURLWithPath: kPrefsQueuePath), options: .atomic
            )
            return enabled ? "Seffafligi azaltma kuyruga alindi." : "Normal seffaflik kuyruga alindi."
        } catch {
            return "Ayar yazilamadi: \(error.localizedDescription)"
        }
    }

    static func currentSSID() -> String {
        guard let raw = readBounded(kWifiPath, maxBytes: 512) else {
            return "Tanimlanmamis"
        }
        let first = raw.split(separator: "\n", omittingEmptySubsequences: false).first.map(String.init) ?? ""
        let trimmed = first.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Tanimlanmamis" : trimmed
    }

    static func queueStatus() -> String {
        let s = (readBounded(kStatusPath, maxBytes: 512) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return s.isEmpty ? "Hazir" : s
    }

    static func queueWifi(ssid: String, password: String) -> String {
        do {
            try FileManager.default.createDirectory(atPath: kQueueDir, withIntermediateDirectories: true)
            try? FileManager.default.removeItem(atPath: kStatusPath)
            try Data("\(ssid)\n\(password)\n".utf8).write(to: URL(fileURLWithPath: kWifiQueuePath), options: .atomic)
            return "Wi-Fi kaydedildi. Bir sonraki acilista baglanacak."
        } catch {
            return "Wi-Fi yazilamadi: \(error.localizedDescription)"
        }
    }

    static func isWallpaperEnabled() -> Bool {
        !FileManager.default.fileExists(atPath: kWallpaperOffPath)
    }

    static func setWallpaperEnabled(_ enabled: Bool) -> String {
        let fm = FileManager.default
        do {
            if enabled {
                if fm.fileExists(atPath: kWallpaperOffPath) {
                    try fm.removeItem(atPath: kWallpaperOffPath)
                }
                return "Duvar kagidi acildi (~3 saniyede guncellenir)."
            } else {
                try Data("off\n".utf8).write(to: URL(fileURLWithPath: kWallpaperOffPath), options: .atomic)
                return "Duvar kagidi kapatildi (~3 saniyede gizlenir)."
            }
        } catch {
            return "Islem basarisiz: \(error.localizedDescription)"
        }
    }

    static func saveWallpaperImage(_ source: UIImage) -> String {
        let size = CGSize(width: 750, height: 1334)
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        let renderer = UIGraphicsImageRenderer(size: size, format: fmt)
        let img = renderer.image { _ in
            let sw = max(1.0, source.size.width)
            let sh = max(1.0, source.size.height)
            let scale = max(size.width / sw, size.height / sh)
            let dw = sw * scale
            let dh = sh * scale
            source.draw(in: CGRect(x: (size.width - dw) * 0.5, y: (size.height - dh) * 0.5, width: dw, height: dh))
        }
        guard let png = img.pngData() else {
            return "PNG donusturme basarisiz."
        }
        do {
            try FileManager.default.createDirectory(atPath: kDropDir, withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: kWallpaperOffPath) {
                try FileManager.default.removeItem(atPath: kWallpaperOffPath)
            }
            try png.write(to: URL(fileURLWithPath: kWallpaperPath), options: .atomic)
            return "Duvar kagidi kaydedildi (~3 saniyede ana ekranda gorunur)."
        } catch {
            return "Duvar kagidi yazilamadi: \(error.localizedDescription)"
        }
    }

    static func readCrashLogTail() -> String {
        guard let raw = readBounded(kCrashLogPath, maxBytes: 8192, fromTail: true), !raw.isEmpty else {
            return "Henuz kaydedilmis uygulama hatasi yok."
        }
        return raw
    }

    static func clearCrashLog() {
        try? Data().write(to: URL(fileURLWithPath: kCrashLogPath), options: .atomic)
    }
}

// MARK: - Procedural Wallpaper Presets

struct WallpaperPreset {
    let title: String
    let subtitle: String
    let topColor: UIColor
    let midColor: UIColor
    let bottomColor: UIColor
    let glowA: UIColor
    let glowB: UIColor

    func render(size: CGSize) -> UIImage {
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1.0
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: size, format: fmt).image { ctx in
            let cg = ctx.cgContext
            let space = CGColorSpaceCreateDeviceRGB()
            let colors = [topColor.cgColor, midColor.cgColor, bottomColor.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: space, colors: colors, locations: [0.0, 0.52, 1.0]) {
                cg.drawLinearGradient(grad, start: CGPoint(x: 0, y: 0), end: CGPoint(x: size.width * 0.25, y: size.height), options: [])
            }
            let glowColorsA = [glowA.withAlphaComponent(0.55).cgColor, glowA.withAlphaComponent(0.0).cgColor] as CFArray
            if let gA = CGGradient(colorsSpace: space, colors: glowColorsA, locations: [0.0, 1.0]) {
                let c = CGPoint(x: size.width * 0.78, y: size.height * 0.28)
                cg.drawRadialGradient(gA, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width * 0.72, options: [])
            }
            let glowColorsB = [glowB.withAlphaComponent(0.45).cgColor, glowB.withAlphaComponent(0.0).cgColor] as CFArray
            if let gB = CGGradient(colorsSpace: space, colors: glowColorsB, locations: [0.0, 1.0]) {
                let c = CGPoint(x: size.width * 0.22, y: size.height * 0.74)
                cg.drawRadialGradient(gB, startCenter: c, startRadius: 0, endCenter: c, endRadius: size.width * 0.78, options: [])
            }
        }
    }

    static let presets: [WallpaperPreset] = [
        WallpaperPreset(
            title: "iOS 16 Okyanus",
            subtitle: "Derin lacivert ve turkuaz aurora dalgalari",
            topColor: UIColor(red: 0.04, green: 0.11, blue: 0.28, alpha: 1),
            midColor: UIColor(red: 0.06, green: 0.34, blue: 0.56, alpha: 1),
            bottomColor: UIColor(red: 0.03, green: 0.09, blue: 0.19, alpha: 1),
            glowA: UIColor(red: 0.20, green: 0.82, blue: 0.96, alpha: 1),
            glowB: UIColor(red: 0.16, green: 0.45, blue: 0.98, alpha: 1)
        ),
        WallpaperPreset(
            title: "Gece Aurora",
            subtitle: "Koyu uzay moru ve camgobegi kutup isiklari",
            topColor: UIColor(red: 0.06, green: 0.04, blue: 0.16, alpha: 1),
            midColor: UIColor(red: 0.18, green: 0.09, blue: 0.36, alpha: 1),
            bottomColor: UIColor(red: 0.02, green: 0.12, blue: 0.18, alpha: 1),
            glowA: UIColor(red: 0.18, green: 0.92, blue: 0.72, alpha: 1),
            glowB: UIColor(red: 0.68, green: 0.28, blue: 0.96, alpha: 1)
        ),
        WallpaperPreset(
            title: "Gun Batimi",
            subtitle: "Mercan, altin ve derin erik tonlari",
            topColor: UIColor(red: 0.19, green: 0.06, blue: 0.24, alpha: 1),
            midColor: UIColor(red: 0.74, green: 0.24, blue: 0.28, alpha: 1),
            bottomColor: UIColor(red: 0.95, green: 0.58, blue: 0.22, alpha: 1),
            glowA: UIColor(red: 1.0, green: 0.78, blue: 0.38, alpha: 1),
            glowB: UIColor(red: 0.92, green: 0.28, blue: 0.54, alpha: 1)
        ),
        WallpaperPreset(
            title: "Zumrut Orman",
            subtitle: "Derin zumrut yesili ve nane isiltisi",
            topColor: UIColor(red: 0.02, green: 0.14, blue: 0.11, alpha: 1),
            midColor: UIColor(red: 0.05, green: 0.34, blue: 0.25, alpha: 1),
            bottomColor: UIColor(red: 0.02, green: 0.09, blue: 0.08, alpha: 1),
            glowA: UIColor(red: 0.32, green: 0.92, blue: 0.62, alpha: 1),
            glowB: UIColor(red: 0.12, green: 0.62, blue: 0.52, alpha: 1)
        ),
        WallpaperPreset(
            title: "Uzay Siyahi",
            subtitle: "AMOLED dostu saf siyah ve gumus halo",
            topColor: UIColor(red: 0.02, green: 0.02, blue: 0.03, alpha: 1),
            midColor: UIColor(red: 0.07, green: 0.08, blue: 0.11, alpha: 1),
            bottomColor: UIColor(red: 0.01, green: 0.01, blue: 0.02, alpha: 1),
            glowA: UIColor(red: 0.55, green: 0.65, blue: 0.85, alpha: 1),
            glowB: UIColor(red: 0.38, green: 0.42, blue: 0.52, alpha: 1)
        ),
        WallpaperPreset(
            title: "Klasik Mavi",
            subtitle: "Apple tarzi safir mavi katmanli zemin",
            topColor: UIColor(red: 0.04, green: 0.28, blue: 0.72, alpha: 1),
            midColor: UIColor(red: 0.12, green: 0.48, blue: 0.94, alpha: 1),
            bottomColor: UIColor(red: 0.05, green: 0.18, blue: 0.48, alpha: 1),
            glowA: UIColor(red: 0.48, green: 0.84, blue: 1.0, alpha: 1),
            glowB: UIColor(red: 0.16, green: 0.38, blue: 0.92, alpha: 1)
        )
    ]
}

// MARK: - Tab 1: Sistem & Guc

final class SystemPowerViewController: UITableViewController {
    private var telemetry = HerolteTelemetry()
    private var timer: Timer?
    private var isRefreshing = false

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Sistem & Guc"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(refreshNow))
        refreshNow()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshNow()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            if !self.tableView.isTracking && !self.tableView.isDecelerating {
                self.refreshNow()
            }
        }
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        timer?.invalidate()
        timer = nil
    }

    @objc private func refreshNow() {
        guard !isRefreshing else { return }
        isRefreshing = true
        DispatchQueue.global(qos: .utility).async {
            let t = ControlBridge.readTelemetry()
            DispatchQueue.main.async {
                self.telemetry = t
                self.isRefreshing = false
                self.tableView.reloadData()
            }
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 4 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        switch section {
        case 0: return "Anlik Donanim Durumu"
        case 1: return "Termal Profil"
        case 2: return "Gorunum & Performans"
        default: return "Guc & Kurtarma (Exynos PMU)"
        }
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section {
        case 0: return 5
        case 1: return 3
        case 2: return 1
        default: return 3
        }
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        switch indexPath.section {
        case 0:
            cell.selectionStyle = .none
            if !telemetry.available {
                cell.textLabel?.text = "/dev/herolte_ctl"
                cell.detailTextLabel?.text = "Erisilemiyor"
                return cell
            }
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "SoC Sicakligi (Max)"
                cell.detailTextLabel?.text = "\(telemetry.socMax) °C (B:\(telemetry.bigC) L:\(telemetry.littleC) G:\(telemetry.gpuC))"
            case 1:
                cell.textLabel?.text = "Pil Sicakligi"
                let batC = String(format: "%.1f", Double(telemetry.batDC) / 10.0)
                cell.detailTextLabel?.text = "\(batC) °C"
            case 2:
                cell.textLabel?.text = "CPU / GPU Frekansi"
                cell.detailTextLabel?.text = "\(telemetry.cpuMHz) MHz (\(telemetry.cpuState)) / \(telemetry.gpuMHz) MHz"
            case 3:
                cell.textLabel?.text = "Termal Esik & Dusurme"
                cell.detailTextLabel?.text = "\(telemetry.hotC)°C / \(telemetry.dvfsDrops) drop"
            default:
                cell.textLabel?.text = "Baslatma Modu"
                cell.detailTextLabel?.text = telemetry.rebootMode == "recovery" ? "TWRP Recovery" : "Normal (iOS)"
            }
        case 1:
            let opts: [(key: String, title: String)] = [
                ("cool", "Serin (55°C • En soguk)"),
                ("balanced", "Dengeli (62°C • Varsayilan)"),
                ("perf", "Performans (72°C • Tam hiz)")
            ]
            let item = opts[indexPath.row]
            cell.textLabel?.text = item.title
            cell.accessoryType = (telemetry.profile == item.key) ? .checkmark : .none
        case 2:
            cell.selectionStyle = .none
            cell.textLabel?.text = "Seffafligi Azalt (Daha Akici UI)"
            let sw = UISwitch()
            sw.isOn = UIAccessibility.isReduceTransparencyEnabled
            sw.addTarget(self, action: #selector(toggleTransparency(_:)), for: .valueChanged)
            cell.accessoryView = sw
        default:
            switch indexPath.row {
            case 0:
                cell.textLabel?.text = "Telefonu Kapat"
                cell.textLabel?.textColor = .systemRed
                cell.detailTextLabel?.text = "PS_HOLD Kapatma"
            case 1:
                cell.textLabel?.text = "Yeniden Baslat"
                cell.textLabel?.textColor = .systemBlue
                cell.detailTextLabel?.text = "Temiz SWRESET"
            default:
                cell.textLabel?.text = "TWRP Recovery'ye Gir"
                cell.textLabel?.textColor = .systemOrange
                cell.detailTextLabel?.text = "Recovery Modu"
            }
        }
        return cell
    }

    @objc private func toggleTransparency(_ sender: UISwitch) {
        let msg = ControlBridge.queueReduceTransparency(sender.isOn)
        showAlert(title: "Gorunum Ayari", message: msg)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 {
            let keys = ["cool", "balanced", "perf"]
            let k = keys[indexPath.row]
            if ControlBridge.writeCtl("profile=\(k)") {
                refreshNow()
            } else {
                showAlert(title: "Hata", message: "/dev/herolte_ctl yazilamadi.")
            }
        } else if indexPath.section == 3 {
            let actions: [(cmd: String, title: String, desc: String)] = [
                ("poweroff", "Telefon Kapatilsin mi?", "Dosya sistemleri esitlenip donanim gucu kesilecek."),
                ("reboot", "Telefon Yeniden Baslatilsin mi?", "Sistem temiz sekilde yeniden baslatilacak."),
                ("recovery", "TWRP Recovery'ye Gecilsin mi?", "Cihaz dogrudan TWRP kurtarma ekraninda acilacak.")
            ]
            let act = actions[indexPath.row]
            let a = UIAlertController(title: act.title, message: act.desc, preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
            a.addAction(UIAlertAction(title: "Onayla", style: indexPath.row == 0 ? .destructive : .default) { _ in
                let res = ControlBridge.queuePower(act.cmd)
                self.showAlert(title: "Guc", message: res)
            })
            present(a, animated: true)
        }
    }

    private func showAlert(title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }
}

// MARK: - Tab 2: Duvar Kagidi

final class WallpaperViewController: UITableViewController {
    private let presets = WallpaperPreset.presets
    private lazy var thumbs: [UIImage] = presets.map { $0.render(size: CGSize(width: 44, height: 78)) }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Duvar Kagidi"
        tableView.rowHeight = 64
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Genel" : "Hazir Apple Tarzi Duvar Kagitlari (Canli)"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? 2 : presets.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        if indexPath.section == 0 {
            if indexPath.row == 0 {
                cell.selectionStyle = .none
                cell.textLabel?.text = "Ana Ekran Duvar Kagidi"
                cell.detailTextLabel?.text = ControlBridge.isWallpaperEnabled() ? "Acik (/private/var/herolte/wallpaper.png)" : "Kapali (Siyah)"
                let sw = UISwitch()
                sw.isOn = ControlBridge.isWallpaperEnabled()
                sw.addTarget(self, action: #selector(toggleWallpaper(_:)), for: .valueChanged)
                cell.accessoryView = sw
            } else {
                cell.textLabel?.text = "URL'den Duvar Kagidi Indir"
                cell.detailTextLabel?.text = "PNG veya JPEG baglantisi girin"
                cell.accessoryType = .disclosureIndicator
            }
            return cell
        }

        let p = presets[indexPath.row]
        cell.textLabel?.text = p.title
        cell.detailTextLabel?.text = p.subtitle
        cell.imageView?.image = thumbs[indexPath.row]
        cell.imageView?.layer.cornerRadius = 6
        cell.imageView?.clipsToBounds = true
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    @objc private func toggleWallpaper(_ sender: UISwitch) {
        let msg = ControlBridge.setWallpaperEnabled(sender.isOn)
        tableView.reloadData()
        showAlert(title: "Duvar Kagidi", message: msg)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 && indexPath.row == 1 {
            promptImageURL()
            return
        }
        guard indexPath.section == 1 else { return }
        let preset = presets[indexPath.row]
        DispatchQueue.global(qos: .userInitiated).async {
            let full = preset.render(size: CGSize(width: 750, height: 1334))
            let msg = ControlBridge.saveWallpaperImage(full)
            DispatchQueue.main.async {
                self.tableView.reloadData()
                self.showAlert(title: preset.title, message: msg)
            }
        }
    }

    private func promptImageURL() {
        let a = UIAlertController(title: "Gorsel URL", message: "PNG veya JPEG gorsel adresi girin.", preferredStyle: .alert)
        a.addTextField { $0.placeholder = "https://.../wallpaper.png"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Indir", style: .default) { _ in
            let s = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let url = URL(string: s), ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
                self.showAlert(title: "Hata", message: "Gecerli bir URL girin.")
                return
            }
            var req = URLRequest(url: url, timeoutInterval: 20)
            req.setValue("HeroControl/3.0 (iPhone; iOS 16.7.16)", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: req) { data, resp, err in
                DispatchQueue.main.async {
                    if let err = err {
                        self.showAlert(title: "Hata", message: err.localizedDescription)
                        return
                    }
                    if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                        self.showAlert(title: "Hata", message: "HTTP \(http.statusCode)")
                        return
                    }
                    guard let d = data, let img = UIImage(data: d) else {
                        self.showAlert(title: "Hata", message: "Indirilen veri gecerli bir gorsel degil.")
                        return
                    }
                    let msg = ControlBridge.saveWallpaperImage(img)
                    self.tableView.reloadData()
                    self.showAlert(title: "Duvar Kagidi", message: msg)
                }
            }.resume()
        })
        present(a, animated: true)
    }

    private func showAlert(title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }
}

// MARK: - Tab 3: Wi-Fi & Tani

final class CrashLogViewController: UIViewController {
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cokme Gunlugu"
        view.backgroundColor = .systemBackground
        textView.isEditable = false
        textView.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)
        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            textView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 8),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -8)
        ])
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Temizle", style: .plain, target: self, action: #selector(clearLogs))
        reload()
    }

    private func reload() {
        textView.text = ControlBridge.readCrashLogTail()
    }

    @objc private func clearLogs() {
        ControlBridge.clearCrashLog()
        reload()
    }
}

final class WifiDiagnosticsViewController: UITableViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Wi-Fi & Tani"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(reload))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        reload()
    }

    @objc private func reload() {
        tableView.reloadData()
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Wi-Fi (WPA2)" : "Uygulama Kararliligi & Kuyruk"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int { 2 }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        if indexPath.section == 0 {
            if indexPath.row == 0 {
                cell.selectionStyle = .none
                cell.textLabel?.text = "Kayitli Ag (SSID)"
                cell.detailTextLabel?.text = ControlBridge.currentSSID()
            } else {
                cell.textLabel?.text = "Wi-Fi Agini / Sifresini Degistir"
                cell.detailTextLabel?.text = "Yeniden baslatmada otomatik baglanir"
                cell.accessoryType = .disclosureIndicator
            }
        } else {
            if indexPath.row == 0 {
                cell.selectionStyle = .none
                cell.textLabel?.text = "Son Arka Plan Durumu"
                cell.detailTextLabel?.text = ControlBridge.queueStatus()
                cell.detailTextLabel?.numberOfLines = 2
            } else {
                cell.textLabel?.text = "Son Uygulama Hata Kayitlari (last-crashes.log)"
                let preview = ControlBridge.readCrashLogTail().split(separator: "\n").last.map(String.init) ?? ""
                cell.detailTextLabel?.text = preview.isEmpty ? "Bos" : preview
                cell.accessoryType = .disclosureIndicator
            }
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 0 && indexPath.row == 1 {
            promptWifi()
        } else if indexPath.section == 1 && indexPath.row == 1 {
            navigationController?.pushViewController(CrashLogViewController(), animated: true)
        }
    }

    private func promptWifi() {
        let a = UIAlertController(title: "Wi-Fi Agi (WPA2)", message: "Kaydedilen ag sonraki acilista baglanir.", preferredStyle: .alert)
        a.addTextField {
            $0.placeholder = "Ag adi (SSID)"
            let cur = ControlBridge.currentSSID()
            $0.text = (cur == "Tanimlanmamis") ? "" : cur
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
            guard !ssid.isEmpty else { return }
            let msg = ControlBridge.queueWifi(ssid: ssid, password: pass)
            self.reload()
            let done = UIAlertController(title: "Wi-Fi", message: msg, preferredStyle: .alert)
            done.addAction(UIAlertAction(title: "Tamam", style: .default))
            self.present(done, animated: true)
        })
        present(a, animated: true)
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication,
                     didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let sysNav = UINavigationController(rootViewController: SystemPowerViewController(style: .insetGrouped))
        sysNav.navigationBar.prefersLargeTitles = true
        sysNav.tabBarItem = UITabBarItem(title: "Sistem & Guc", image: UIImage(systemName: "cpu"), tag: 0)

        let wpNav = UINavigationController(rootViewController: WallpaperViewController(style: .insetGrouped))
        wpNav.navigationBar.prefersLargeTitles = true
        wpNav.tabBarItem = UITabBarItem(title: "Duvar Kagidi", image: UIImage(systemName: "photo"), tag: 1)

        let diagNav = UINavigationController(rootViewController: WifiDiagnosticsViewController(style: .insetGrouped))
        diagNav.navigationBar.prefersLargeTitles = true
        diagNav.tabBarItem = UITabBarItem(title: "Wi-Fi & Tani", image: UIImage(systemName: "wifi"), tag: 2)

        let tabs = UITabBarController()
        tabs.viewControllers = [sysNav, wpNav, diagNav]

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = tabs
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

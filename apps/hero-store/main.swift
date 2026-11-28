// HeroStore: On-device plain-arm64 IPA & AltStore repository installer
// for Samsung Galaxy S7 (herolte) running iOS 16.7.16 on XNU.
// Downloads AltStore JSON sources or direct .ipa URLs, extracts Payload/*.app
// in pure Swift + Apple Compression, verifies plain arm64 & unencrypted Mach-O,
// and hands off to /private/var/herolte/queue/ for live LaunchServices registration.
import UIKit
import Foundation
import Compression

// MARK: - Models
struct StoreApp: Codable {
    let name: String
    let bundleIdentifier: String
    let developer: String
    let version: String
    let minOSVersion: String?
    let descriptionText: String
    let downloadURL: String
    let sizeBytes: Int64?
    let sourceName: String
}

struct StoreSource: Codable, Equatable {
    let name: String
    let url: String
}

enum StoreError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let m): return m
        }
    }
}

// MARK: - Data Binary Helpers (Alignment-safe)
private extension Data {
    func u16LE(_ off: Int) -> UInt16 {
        guard off >= 0 && off + 2 <= count else { return 0 }
        return UInt16(self[off]) | (UInt16(self[off + 1]) << 8)
    }
    func u32LE(_ off: Int) -> UInt32 {
        guard off >= 0 && off + 4 <= count else { return 0 }
        return UInt32(self[off]) |
            (UInt32(self[off + 1]) << 8) |
            (UInt32(self[off + 2]) << 16) |
            (UInt32(self[off + 3]) << 24)
    }
    func u32BE(_ off: Int) -> UInt32 {
        guard off >= 0 && off + 4 <= count else { return 0 }
        return (UInt32(self[off]) << 24) |
            (UInt32(self[off + 1]) << 16) |
            (UInt32(self[off + 2]) << 8) |
            UInt32(self[off + 3])
    }
    func u64BE(_ off: Int) -> UInt64 {
        guard off >= 0 && off + 8 <= count else { return 0 }
        return (UInt64(u32BE(off)) << 32) | UInt64(u32BE(off + 4))
    }
}

// MARK: - Pure Swift ZIP / IPA Extractor
enum ZipExtractor {
    static func extractIPA(at ipaURL: URL, to stagingRoot: URL) throws -> URL {
        let data = try Data(contentsOf: ipaURL, options: .mappedIfSafe)
        guard data.count >= 22 else {
            throw StoreError.message("IPA dosyasi cok kucuk veya bozuk.")
        }
        // Find End of Central Directory (0x06054b50)
        let minOff = Swift.max(0, data.count - 65557)
        var eocdOff = -1
        var i = data.count - 22
        while i >= minOff {
            if data.u32LE(i) == 0x06054b50 {
                eocdOff = i
                break
            }
            i -= 1
        }
        guard eocdOff >= 0 else {
            throw StoreError.message("Gecersiz ZIP/IPA arsivi (EOCD bulunamadi).")
        }
        let cdCount = Int(data.u16LE(eocdOff + 10))
        let cdOffset = Int(data.u32LE(eocdOff + 16))
        guard cdOffset >= 0 && cdOffset < eocdOff else {
            throw StoreError.message("ZIP merkezi dizin adresi gecersiz.")
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: stagingRoot.path) {
            try fm.removeItem(at: stagingRoot)
        }
        try fm.createDirectory(at: stagingRoot, withIntermediateDirectories: true)

        var pos = cdOffset
        var appBundleName: String? = nil

        for _ in 0..<cdCount {
            guard pos + 46 <= data.count, data.u32LE(pos) == 0x02014b50 else {
                throw StoreError.message("ZIP dizin kaydi bozuk.")
            }
            let method = data.u16LE(pos + 10)
            let compSize = Int(data.u32LE(pos + 20))
            let uncompSize = Int(data.u32LE(pos + 24))
            let nameLen = Int(data.u16LE(pos + 28))
            let extraLen = Int(data.u16LE(pos + 30))
            let commentLen = Int(data.u16LE(pos + 32))
            let extAttr = data.u32LE(pos + 38)
            let localHdrOff = Int(data.u32LE(pos + 42))

            let nameStart = pos + 46
            guard nameStart + nameLen <= data.count else {
                throw StoreError.message("ZIP dosya adi sinir disinda.")
            }
            let rawName = String(data: data.subdata(in: nameStart..<(nameStart + nameLen)), encoding: .utf8) ?? ""
            pos = nameStart + nameLen + extraLen + commentLen

            if rawName.contains("..") || rawName.hasPrefix("/") {
                throw StoreError.message("Guvenlik ihlali: gecersiz arsiv yolu.")
            }
            guard rawName.hasPrefix("Payload/") else { continue }
            let parts = rawName.split(separator: "/", omittingEmptySubsequences: true)
            guard parts.count >= 2 else { continue }
            let bundleDir = String(parts[1])
            guard bundleDir.hasSuffix(".app") else { continue }

            if let existing = appBundleName, existing != bundleDir {
                throw StoreError.message("IPA icinde birden fazla .app bulundu.")
            }
            appBundleName = bundleDir

            // Skip symlinks (mode 0120000 in upper 16 bits of external attributes)
            if ((extAttr >> 16) & 0o170000) == 0o120000 {
                continue
            }
            let destURL = stagingRoot.appendingPathComponent(rawName)
            if rawName.hasSuffix("/") {
                try fm.createDirectory(at: destURL, withIntermediateDirectories: true)
                continue
            }

            try fm.createDirectory(at: destURL.deletingLastPathComponent(), withIntermediateDirectories: true)
            guard localHdrOff + 30 <= data.count, data.u32LE(localHdrOff) == 0x04034b50 else {
                throw StoreError.message("ZIP yerel dosya basligi bozuk.")
            }
            let lNameLen = Int(data.u16LE(localHdrOff + 26))
            let lExtraLen = Int(data.u16LE(localHdrOff + 28))
            let payloadOff = localHdrOff + 30 + lNameLen + lExtraLen
            guard payloadOff >= 0 && payloadOff + compSize <= data.count else {
                throw StoreError.message("ZIP dosya verisi tasip bozulmus.")
            }
            let compSlice = data.subdata(in: payloadOff..<(payloadOff + compSize))

            let outData: Data
            if method == 0 {
                outData = compSlice
            } else if method == 8 {
                if uncompSize == 0 && compSize <= 2 {
                    outData = Data()
                } else {
                    outData = try inflateRawDeflate(compSlice, expectedSize: uncompSize)
                }
            } else {
                throw StoreError.message("Desteklenmeyen ZIP sikistirma yontemi (\(method)).")
            }
            try outData.write(to: destURL, options: .atomic)
        }

        guard let foundName = appBundleName else {
            throw StoreError.message("IPA icinde Payload/*.app paketi bulunamadi.")
        }
        return stagingRoot.appendingPathComponent("Payload").appendingPathComponent(foundName)
    }

    private static func inflateRawDeflate(_ src: Data, expectedSize: Int) throws -> Data {
        if src.isEmpty { return Data() }
        var cap = Swift.max(expectedSize + 1024, 4096)
        for _ in 0..<3 {
            var dst = [UInt8](repeating: 0, count: cap)
            let decoded: Int = src.withUnsafeBytes { rawSrc in
                guard let sPtr = rawSrc.bindMemory(to: UInt8.self).baseAddress else { return 0 }
                return compression_decode_buffer(&dst, cap, sPtr, src.count, nil, COMPRESSION_ZLIB)
            }
            if decoded > 0 && decoded < cap {
                return Data(dst.prefix(decoded))
            }
            if decoded == 0 && expectedSize == 0 {
                return Data()
            }
            cap *= 4
            if cap > 160 * 1024 * 1024 { break }
        }
        throw StoreError.message("IPA DEFLATE verisi acilamadi (dosya bozuk veya cok buyuk).")
    }
}

// MARK: - Mach-O Validator (Plain arm64 + Unencrypted Check)
enum MachOValidator {
    private static let cpuTypeARM64: UInt32 = 0x0100000c
    private static let lcEncryptionInfo: UInt32 = 0x21
    private static let lcEncryptionInfo64: UInt32 = 0x2c

    static func validateBundle(at appURL: URL) throws {
        let fm = FileManager.default
        guard let en = fm.enumerator(at: appURL, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]) else {
            throw StoreError.message("Uygulama icerigi okunamadi.")
        }
        var machoCount = 0
        for case let fileURL as URL in en {
            let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
            if vals?.isSymbolicLink == true || vals?.isRegularFile != true { continue }
            guard let fh = try? FileHandle(forReadingFrom: fileURL) else { continue }
            let head = (try? fh.read(upToCount: 4)) ?? Data()
            try? fh.close()
            if head.count < 4 { continue }

            let le = head.u32LE(0)
            let be = head.u32BE(0)
            let isThin = (le == 0xfeedfacf || le == 0xfeedface)
            let isFat = (be == 0xcafebabe || be == 0xcafebabf)
            if !isThin && !isFat { continue }

            let data = try Data(contentsOf: fileURL, options: .mappedIfSafe)
            var slices: [(cpu: UInt32, sub: UInt32, off: Int, size: Int)] = []
            if isFat {
                let nfat = Int(data.u32BE(4))
                if nfat == 0 || nfat > 16 { continue } // Ignore non-Mach-O Java class magic
                let wide = (be == 0xcafebabf)
                let stride = wide ? 32 : 20
                if 8 + nfat * stride > data.count { continue }
                for idx in 0..<nfat {
                    let base = 8 + idx * stride
                    let ct = data.u32BE(base)
                    let st = data.u32BE(base + 4) & 0xffffff
                    let off = wide ? Int(data.u64BE(base + 8)) : Int(data.u32BE(base + 8))
                    let sz = wide ? Int(data.u64BE(base + 16)) : Int(data.u32BE(base + 12))
                    slices.append((ct, st, off, sz))
                }
                if !slices.contains(where: { ($0.cpu & 0xffffff) == 12 || ($0.cpu & 0xffffff) == 7 }) {
                    continue
                }
            } else {
                let ct = data.u32LE(4)
                let st = data.u32LE(8) & 0xffffff
                slices.append((ct, st, 0, data.count))
            }

            machoCount += 1
            let name = fileURL.lastPathComponent
            let plainARM64 = slices.filter { $0.cpu == cpuTypeARM64 && $0.sub != 2 }
            if plainARM64.isEmpty {
                throw StoreError.message("\(name): Sadece arm64e (iPhone XS+) derlenmis; S7 duz arm64 gerektirir.")
            }
            for s in plainARM64 {
                if sliceEncrypted(data, sliceOff: s.off, sliceSize: s.size) {
                    throw StoreError.message("\(name): FairPlay DRM ile sifrelenmis (App Store IPA). Sadece sifresiz/acik kaynak IPA kurulabilir.")
                }
            }
        }
        if machoCount == 0 {
            throw StoreError.message("Uygulama icinde calistirilabilir Mach-O dosyasi yok.")
        }
    }

    private static func sliceEncrypted(_ data: Data, sliceOff: Int, sliceSize: Int) -> Bool {
        guard sliceOff + 32 <= data.count else { return false }
        let magic = data.u32LE(sliceOff)
        let hdrSize = (magic == 0xfeedfacf) ? 32 : 28
        let ncmds = Int(data.u32LE(sliceOff + 16))
        var p = sliceOff + hdrSize
        let limit = Swift.min(data.count, sliceOff + sliceSize)
        for _ in 0..<ncmds {
            guard p + 8 <= limit else { break }
            let cmd = data.u32LE(p)
            let cmdSize = Int(data.u32LE(p + 4))
            if cmdSize < 8 || p + cmdSize > limit { break }
            if (cmd == lcEncryptionInfo || cmd == lcEncryptionInfo64) && p + 20 <= limit {
                if data.u32LE(p + 16) != 0 {
                    return true
                }
            }
            p += cmdSize
        }
        return false
    }
}

// MARK: - Live Queue Bridge (/private/var/herolte/queue/)
enum QueueInstaller {
    static let queueDir = "/private/var/herolte/queue"
    static let installDir = "/private/var/herolte/queue/install"
    static let readyFile = "/private/var/herolte/queue/install/.ready"
    static let removeFile = "/private/var/herolte/queue/remove.txt"
    static let statusFile = "/private/var/herolte/queue/status.txt"

    static func queueInstall(appURL: URL, completion: @escaping (String) -> Void) {
        let fm = FileManager.default
        let name = appURL.lastPathComponent
        let dstURL = URL(fileURLWithPath: installDir).appendingPathComponent(name)
        do {
            try fm.createDirectory(atPath: installDir, withIntermediateDirectories: true)
            if fm.fileExists(atPath: dstURL.path) {
                try fm.removeItem(at: dstURL)
            }
            try fm.moveItem(at: appURL, to: dstURL)
            try? fm.removeItem(atPath: statusFile)
            try "ready\n".write(toFile: readyFile, atomically: true, encoding: .utf8)
        } catch {
            DispatchQueue.main.async {
                completion("Kuyruga alinamadi: \(error.localizedDescription)")
            }
            return
        }
        pollStatus(attemptsLeft: 60, completion: completion)
    }

    static func queueRemove(bundleFolderName: String, completion: @escaping (String) -> Void) {
        let fm = FileManager.default
        do {
            try fm.createDirectory(atPath: queueDir, withIntermediateDirectories: true)
            try? fm.removeItem(atPath: statusFile)
            try "\(bundleFolderName)\n".write(toFile: removeFile, atomically: true, encoding: .utf8)
        } catch {
            DispatchQueue.main.async {
                completion("Kaldirma kuyruga alinamadi: \(error.localizedDescription)")
            }
            return
        }
        pollStatus(attemptsLeft: 40, completion: completion)
    }

    private static func pollStatus(attemptsLeft: Int, completion: @escaping (String) -> Void) {
        if let txt = try? String(contentsOfFile: statusFile, encoding: .utf8) {
            let clean = txt.trimmingCharacters(in: .whitespacesAndNewlines)
            if !clean.isEmpty {
                DispatchQueue.main.async { completion(clean) }
                return
            }
        }
        if attemptsLeft <= 0 {
            DispatchQueue.main.async {
                completion("Zaman asimi: hero-run yanit vermedi (yeni hero-run imaji gerektirir).")
            }
            return
        }
        DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.5) {
            pollStatus(attemptsLeft: attemptsLeft - 1, completion: completion)
        }
    }
}

// MARK: - Store Source Repository Manager
final class SourceStore {
    static let shared = SourceStore()
    private let key = "herostore.sources.v1"

    var sources: [StoreSource] {
        get {
            if let data = UserDefaults.standard.data(forKey: key),
               let arr = try? JSONDecoder().decode([StoreSource].self, from: data), !arr.isEmpty {
                return arr
            }
            return [StoreSource(name: "AltStore (Resmi)", url: "https://apps.altstore.io")]
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: key)
            }
        }
    }

    func fetchAll(completion: @escaping ([StoreApp], [String]) -> Void) {
        let current = sources
        let group = DispatchGroup()
        let lock = NSLock()
        var collected: [StoreApp] = []
        var warnings: [String] = []

        for src in current {
            guard let url = URL(string: src.url) else {
                warnings.append("\(src.name): gecersiz URL")
                continue
            }
            group.enter()
            var req = URLRequest(url: url)
            req.timeoutInterval = 20
            req.setValue("HeroStore/1.0 (iOS 16.7; herolte)", forHTTPHeaderField: "User-Agent")
            URLSession.shared.dataTask(with: req) { data, _, err in
                defer { group.leave() }
                if let err = err {
                    lock.lock(); warnings.append("\(src.name): \(err.localizedDescription)"); lock.unlock()
                    return
                }
                guard let data = data,
                      let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let rawApps = root["apps"] as? [[String: Any]] else {
                    lock.lock(); warnings.append("\(src.name): JSON okunamadi"); lock.unlock()
                    return
                }
                let srcTitle = (root["name"] as? String) ?? src.name
                var parsed: [StoreApp] = []
                for a in rawApps {
                    if let app = Self.parseAltStoreApp(a, sourceName: srcTitle) {
                        parsed.append(app)
                    }
                }
                lock.lock(); collected.append(contentsOf: parsed); lock.unlock()
            }.resume()
        }
        group.notify(queue: .main) {
            completion(collected, warnings)
        }
    }

    private static func compareVersion(_ a: String, _ b: String) -> ComparisonResult {
        a.compare(b, options: .numeric)
    }

    private static func parseAltStoreApp(_ dict: [String: Any], sourceName: String) -> StoreApp? {
        guard let name = dict["name"] as? String else { return nil }
        let bid = (dict["bundleIdentifier"] as? String) ?? "unknown"
        let dev = (dict["developerName"] as? String) ?? sourceName
        let baseDesc = (dict["localizedDescription"] as? String) ?? ""

        if let versions = dict["versions"] as? [[String: Any]], !versions.isEmpty {
            // Prefer newest version whose minOSVersion <= 16.7
            let compatible = versions.first { v in
                guard let minOS = v["minOSVersion"] as? String, !minOS.isEmpty else { return true }
                return compareVersion(minOS, "16.7.99") != .orderedDescending
            }
            let chosen = compatible ?? versions[0]
            if let dl = chosen["downloadURL"] as? String, !dl.isEmpty {
                let ver = (chosen["version"] as? String) ?? "1.0"
                let minOS = chosen["minOSVersion"] as? String
                let desc = (chosen["localizedDescription"] as? String) ?? baseDesc
                let sz = (chosen["size"] as? NSNumber)?.int64Value
                return StoreApp(name: name, bundleIdentifier: bid, developer: dev,
                                version: ver, minOSVersion: minOS, descriptionText: desc,
                                downloadURL: dl, sizeBytes: sz, sourceName: sourceName)
            }
        }
        if let dl = dict["downloadURL"] as? String, !dl.isEmpty {
            let ver = (dict["version"] as? String) ?? "1.0"
            let sz = (dict["size"] as? NSNumber)?.int64Value
            return StoreApp(name: name, bundleIdentifier: bid, developer: dev,
                            version: ver, minOSVersion: dict["minOSVersion"] as? String,
                            descriptionText: baseDesc, downloadURL: dl,
                            sizeBytes: sz, sourceName: sourceName)
        }
        return nil
    }
}

// MARK: - Tab 1: Store View Controller
final class StoreViewController: UITableViewController {
    private var apps: [StoreApp] = []
    private var statusText = "Kaynaklar yukleniyor..."
    private var activeTask: URLSessionDownloadTask?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HeroStore"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "app")
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(reloadSources), for: .valueChanged)
        navigationItem.leftBarButtonItem = UIBarButtonItem(title: "+ Repo", style: .plain, target: self, action: #selector(manageRepos))
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "URL .ipa", style: .plain, target: self, action: #selector(promptDirectIPA))
        reloadSources()
    }

    @objc private func reloadSources() {
        SourceStore.shared.fetchAll { [weak self] items, warnings in
            guard let self = self else { return }
            self.apps = items
            if items.isEmpty {
                self.statusText = warnings.isEmpty ? "Uygulama bulunamadi." : warnings.joined(separator: "\n")
            } else {
                self.statusText = ""
            }
            self.refreshControl?.endRefreshing()
            self.tableView.reloadData()
        }
    }

    @objc private func manageRepos() {
        let sheet = UIAlertController(title: "AltStore JSON Kaynaklari", message: "iOS 16 uyumlu sifresiz IPA kaynaklari ekleyin veya silin.", preferredStyle: .actionSheet)
        for src in SourceStore.shared.sources {
            sheet.addAction(UIAlertAction(title: "\(src.name) (Silmek icin dokun)", style: .default) { _ in
                var list = SourceStore.shared.sources
                if list.count > 1 {
                    list.removeAll { $0 == src }
                    SourceStore.shared.sources = list
                    self.reloadSources()
                }
            })
        }
        sheet.addAction(UIAlertAction(title: "+ Yeni Repo URL Ekle", style: .default) { _ in
            self.promptAddRepo()
        })
        sheet.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        present(sheet, animated: true)
    }

    private func promptAddRepo() {
        let a = UIAlertController(title: "AltStore Kaynak URL", message: "Ornek: https://.../apps.json", preferredStyle: .alert)
        a.addTextField {
            $0.placeholder = "https://..."
            $0.keyboardType = .URL
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
        }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Ekle", style: .default) { _ in
            let urlStr = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard let u = URL(string: urlStr), (u.scheme == "http" || u.scheme == "https") else {
                self.showAlert(title: "Hata", message: "Gecerli bir http/https URL girin.")
                return
            }
            var list = SourceStore.shared.sources
            let host = u.host ?? "Repo"
            list.append(StoreSource(name: host, url: urlStr))
            SourceStore.shared.sources = list
            self.reloadSources()
        })
        present(a, animated: true)
    }

    @objc private func promptDirectIPA() {
        let a = UIAlertController(title: "Dogrudan .ipa Kur", message: "Sifresiz (decrypted) ve plain arm64 .ipa linkini yapistirin.", preferredStyle: .alert)
        a.addTextField {
            $0.placeholder = "https://.../app.ipa"
            $0.keyboardType = .URL
            $0.autocapitalizationType = .none
            $0.autocorrectionType = .no
        }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Indir ve Kur", style: .default) { _ in
            let urlStr = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !urlStr.isEmpty else { return }
            self.downloadAndInstall(title: "Dogrudan IPA", urlString: urlStr)
        })
        present(a, animated: true)
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int {
        apps.isEmpty ? 1 : apps.count
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "app", for: ip)
        var cfg = UIListContentConfiguration.subtitleCell()
        if apps.isEmpty {
            cfg.text = statusText
            cfg.textProperties.numberOfLines = 0
            cell.accessoryType = .none
        } else {
            let a = apps[ip.row]
            let mbStr = a.sizeBytes.map { String(format: "%.1f MB", Double($0) / (1024.0 * 1024.0)) } ?? ""
            let minStr = a.minOSVersion.map { "iOS \($0)+" } ?? "iOS ?"
            let compatible = a.minOSVersion.map { $0.compare("16.7.99", options: .numeric) != .orderedDescending } ?? true
            cfg.text = "\(a.name)  v\(a.version)"
            cfg.secondaryText = "\(a.developer) · \(minStr) \(mbStr.isEmpty ? "" : "· \(mbStr)")"
            cfg.secondaryTextProperties.color = compatible ? .secondaryLabel : .systemOrange
            cell.accessoryType = .disclosureIndicator
        }
        cell.contentConfiguration = cfg
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        guard !apps.isEmpty else { return }
        let a = apps[ip.row]
        var msg = "Gelistirici: \(a.developer)\nSurum: \(a.version)"
        if let minOS = a.minOSVersion {
            msg += "\nMinimum iOS: \(minOS)"
            if minOS.compare("16.7.99", options: .numeric) == .orderedDescending {
                msg += " (UYARI: iOS 16.7 uzeri istiyor!)"
            }
        }
        if !a.descriptionText.isEmpty {
            let clean = String(a.descriptionText.prefix(240))
            msg += "\n\n\(clean)"
        }
        let alert = UIAlertController(title: a.name, message: msg, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        alert.addAction(UIAlertAction(title: "Indir ve Kur", style: .default) { _ in
            self.downloadAndInstall(title: a.name, urlString: a.downloadURL)
        })
        present(alert, animated: true)
    }

    private func downloadAndInstall(title: String, urlString: String) {
        guard let url = URL(string: urlString) else {
            showAlert(title: "Hata", message: "Gecersiz indirme linki.")
            return
        }
        let progAlert = UIAlertController(title: "\(title)", message: "Indiriliyor...", preferredStyle: .alert)
        progAlert.addAction(UIAlertAction(title: "Iptal", style: .cancel) { _ in
            self.activeTask?.cancel()
        })
        present(progAlert, animated: true)

        var req = URLRequest(url: url)
        req.timeoutInterval = 120
        let task = URLSession.shared.downloadTask(with: req) { [weak self] tmpURL, resp, err in
            guard let self = self else { return }
            if let err = err {
                DispatchQueue.main.async {
                    progAlert.dismiss(animated: true) {
                        self.showAlert(title: "Indirme Hatasi", message: err.localizedDescription)
                    }
                }
                return
            }
            if let http = resp as? HTTPURLResponse, http.statusCode >= 400 {
                DispatchQueue.main.async {
                    progAlert.dismiss(animated: true) {
                        self.showAlert(title: "Sunucu Hatasi", message: "HTTP \(http.statusCode)")
                    }
                }
                return
            }
            guard let tmpURL = tmpURL else { return }

            DispatchQueue.main.async { progAlert.message = "IPA aciliyor ve Mach-O dogrulaniyor..." }
            let workDir = FileManager.default.temporaryDirectory.appendingPathComponent("herostore-\(UUID().uuidString)")
            do {
                let appURL = try ZipExtractor.extractIPA(at: tmpURL, to: workDir)
                try MachOValidator.validateBundle(at: appURL)
                DispatchQueue.main.async { progAlert.message = "Ana ekrana kuruluyor..." }
                QueueInstaller.queueInstall(appURL: appURL) { resultMsg in
                    try? FileManager.default.removeItem(at: workDir)
                    progAlert.dismiss(animated: true) {
                        self.showAlert(title: title, message: resultMsg)
                    }
                }
            } catch {
                try? FileManager.default.removeItem(at: workDir)
                DispatchQueue.main.async {
                    progAlert.dismiss(animated: true) {
                        self.showAlert(title: "Kurulamadi", message: error.localizedDescription)
                    }
                }
            }
        }
        activeTask = task
        task.resume()
    }

    private func showAlert(title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }
}

// MARK: - Tab 2: Installed Custom Apps View Controller
final class InstalledViewController: UITableViewController {
    private var items: [(folder: String, display: String, version: String, bundleId: String)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Yuklu Uygulamalar"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "inst")
        refreshControl = UIRefreshControl()
        refreshControl?.addTarget(self, action: #selector(scan), for: .valueChanged)
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        scan()
    }

    @objc private func scan() {
        let fm = FileManager.default
        let appsURL = URL(fileURLWithPath: "/Applications")
        var list: [(folder: String, display: String, version: String, bundleId: String)] = []
        if let contents = try? fm.contentsOfDirectory(at: appsURL, includingPropertiesForKeys: nil) {
            for dir in contents where dir.pathExtension == "app" {
                let mark = dir.appendingPathComponent(".herolte-app")
                guard fm.fileExists(atPath: mark.path) else { continue }
                let plistURL = dir.appendingPathComponent("Info.plist")
                let dict = (try? NSDictionary(contentsOf: plistURL, error: ())) as? [String: Any]
                let disp = (dict?["CFBundleDisplayName"] as? String) ?? (dict?["CFBundleName"] as? String) ?? dir.lastPathComponent
                let ver = (dict?["CFBundleShortVersionString"] as? String) ?? "?"
                let bid = (dict?["CFBundleIdentifier"] as? String) ?? ""
                list.append((dir.lastPathComponent, disp, ver, bid))
            }
        }
        items = list.sorted { $0.display.localizedCaseInsensitiveCompare($1.display) == .orderedAscending }
        refreshControl?.endRefreshing()
        tableView.reloadData()
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int {
        items.isEmpty ? 1 : items.count
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "inst", for: ip)
        var cfg = UIListContentConfiguration.subtitleCell()
        if items.isEmpty {
            cfg.text = "HeroStore / drop-zone ile kurulu uygulama yok"
            cfg.secondaryText = "Apple sistem uygulamalari guvenlik nedeniyle gizlenir."
            cell.selectionStyle = .none
        } else {
            let it = items[ip.row]
            cfg.text = "\(it.display)  v\(it.version)"
            cfg.secondaryText = "\(it.folder) · \(it.bundleId)"
            cell.selectionStyle = .default
        }
        cell.contentConfiguration = cfg
        return cell
    }

    override func tableView(_ tv: UITableView, didSelectRowAt ip: IndexPath) {
        tv.deselectRow(at: ip, animated: true)
        guard !items.isEmpty else { return }
        let it = items[ip.row]
        let a = UIAlertController(title: it.display, message: "\(it.folder) kaldirilsin mi?", preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Kaldir", style: .destructive) { _ in
            QueueInstaller.queueRemove(bundleFolderName: it.folder) { msg in
                self.scan()
                let res = UIAlertController(title: "Kaldirma", message: msg, preferredStyle: .alert)
                res.addAction(UIAlertAction(title: "Tamam", style: .default))
                self.present(res, animated: true)
            }
        })
        present(a, animated: true)
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication,
                     didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        let storeNav = UINavigationController(rootViewController: StoreViewController(style: .plain))
        storeNav.navigationBar.prefersLargeTitles = true
        storeNav.tabBarItem = UITabBarItem(title: "Magaza", image: UIImage(systemName: "square.and.arrow.down"), tag: 0)

        let instNav = UINavigationController(rootViewController: InstalledViewController(style: .plain))
        instNav.navigationBar.prefersLargeTitles = true
        instNav.tabBarItem = UITabBarItem(title: "Yuklu", image: UIImage(systemName: "square.grid.2x2"), tag: 1)

        let tabs = UITabBarController()
        tabs.viewControllers = [storeNav, instNav]
        w.rootViewController = tabs
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

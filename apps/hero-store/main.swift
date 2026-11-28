import UIKit
import Foundation
import CommonCrypto
import Compression

private let kDropDir = "/private/var/herolte"
private let kQueueDir = kDropDir + "/queue"
private let kInstallDir = kQueueDir + "/install"
private let kReadyFlag = kInstallDir + "/.ready"
private let kRemoveFile = kQueueDir + "/remove.txt"
private let kStatusFile = kQueueDir + "/status.txt"
private let kPowerFile = kQueueDir + "/power.txt"
private let kAppMark = ".herolte-app"
private let kHeroUserAgent = "AltStore/2.1 (iPhone; iOS 16.7.16)"
private let kSourcesDefaultsKey = "herostore.sources.v3"

private let kCuratedFallbackJSON = """
{
  "name": "HeroStore Secme Uygulamalar",
  "identifier": "io.github.xsoleils.herostore.catalog",
  "apps": [
    {
      "name": "Delta",
      "bundleIdentifier": "com.rileytestut.Delta",
      "developerName": "Riley Testut",
      "subtitle": "Retro oyun konsolu emulatoru (NES, SNES, GBA, NDS, N64)",
      "localizedDescription": "Nintendo DS, GBA, SNES, NES ve N64 oyunlarini iOS uzerinde calistiran acik kaynak emulator.",
      "category": "games",
      "iconURL": "https://cdn.altstore.io/file/altstore/images/delta/Delta4.png",
      "version": "2.0.1",
      "downloadURL": "https://cdn.altstore.io/file/altstore/apps/delta/2_0_1.ipa",
      "size": 207457043
    },
    {
      "name": "Clip",
      "bundleIdentifier": "com.rileytestut.Clip",
      "developerName": "Riley Testut",
      "subtitle": "Pano gecmisi yoneticisi",
      "localizedDescription": "Kopyaladiginiz metinleri ve baglantilari kaydeden acik kaynak pano yoneticisi.",
      "category": "utilities",
      "iconURL": "https://user-images.githubusercontent.com/705880/63391981-5326f800-c37a-11e9-99d8-760fd06bb601.png",
      "version": "1.1",
      "downloadURL": "https://cdn.altstore.io/file/altstore/apps/clip/1_1.ipa",
      "size": 578213
    },
    {
      "name": "iSH",
      "bundleIdentifier": "app.ish.iSH",
      "developerName": "Theodore Dubois",
      "subtitle": "Alpine Linux kabugu ve paket yoneticisi",
      "localizedDescription": "iOS icinde calisan Alpine Linux terminali (apk ile Python, vim, ssh, git kurulabilir).",
      "category": "developer",
      "iconURL": "https://ish.app/assets/icon-full.png",
      "version": "1.3.2",
      "downloadURL": "https://github.com/ish-app/ish/releases/download/builds/813/iSH.ipa",
      "size": 4602446
    },
    {
      "name": "UTM SE",
      "bundleIdentifier": "com.utmapp.UTM-SE",
      "developerName": "UTM",
      "subtitle": "JIT gerektirmeyen QEMU sanal makinesi",
      "localizedDescription": "iOS 16 uzerinde JIT gerekmeden Linux ve hafif isletim sistemleri calistiran UTM Slow Edition.",
      "category": "utilities",
      "iconURL": "https://alt.getutm.app/icon.png",
      "version": "5.0.9",
      "downloadURL": "https://github.com/utmapp/UTM/releases/download/v5.0.9-2/UTM-SE.ipa",
      "size": 237418770
    },
    {
      "name": "RetroArch",
      "bundleIdentifier": "com.libretro.RetroArch",
      "developerName": "Libretro",
      "subtitle": "Coklu retro konsol emulatoru",
      "localizedDescription": "Libretro cekirdekleri ile onlarca klasik konsolu destekleyen acik kaynak emulator.",
      "category": "games",
      "iconURL": "https://i.imgur.com/pqgVB0v.png",
      "version": "1.19.1",
      "downloadURL": "https://buildbot.libretro.com/stable/1.19.1/apple/ios-arm64/RetroArch.ipa",
      "size": 337819512
    },
    {
      "name": "iTorrent",
      "bundleIdentifier": "ru.XITRIX.iTorrent",
      "developerName": "Daniil Vinogradov",
      "subtitle": "iOS icin yerel BitTorrent istemcisi",
      "localizedDescription": "Magnet baglantilari ve .torrent dosyalarini dogrudan indiren acik kaynak BitTorrent istemcisi.",
      "category": "utilities",
      "iconURL": "https://i.imgur.com/C3KwMP5.png",
      "version": "2.0.14",
      "downloadURL": "https://github.com/XITRIX/iTorrent/releases/download/v2.0.14-1/iTorrent.ipa",
      "size": 7027297
    },
    {
      "name": "OldOS",
      "bundleIdentifier": "com.zzanehip.OldOS",
      "developerName": "Zane Kleinberg",
      "subtitle": "SwiftUI ile iOS 4 deneyimi",
      "localizedDescription": "Klasik iOS 4 arayuzunu ve uygulamalarini birebir canlandiran acik kaynak proje.",
      "category": "entertainment",
      "iconURL": "https://raw.githubusercontent.com/zzanehip/The-OldOS-Project/master/OldOS/OldOS/Assets.xcassets/AppIcon.appiconset/1024.png",
      "version": "1.0",
      "downloadURL": "https://github.com/zzanehip/The-OldOS-Project/releases/download/1.0_18/OldOS.ipa",
      "size": 88173533
    },
    {
      "name": "Countdown",
      "bundleIdentifier": "com.neoarz.Countdown",
      "developerName": "neoarz",
      "subtitle": "Etkinlik geri sayim araci",
      "localizedDescription": "Onemli tarihler icin sade geri sayim ve hatirlatici uygulamasi.",
      "category": "utilities",
      "iconURL": "https://github.com/neoarz/Countdown-App/raw/main/Assets/CountdownLogo.jpg",
      "version": "1.6",
      "downloadURL": "https://github.com/neoarz/Countdown-App/releases/download/1.6/Countdown.ipa",
      "size": 715711
    },
    {
      "name": "iDOS 2",
      "bundleIdentifier": "com.litchie.idos2",
      "developerName": "Chaoji Li",
      "subtitle": "MS-DOS ve Windows 3.x emulatoru",
      "localizedDescription": "Klasik DOS oyunlari ve yazilimlari icin DOSBox tabanli emulator.",
      "category": "games",
      "version": "2.1",
      "downloadURL": "https://github.com/litchie/dospad/releases/download/2.1/iDOS.ipa",
      "size": 5704322
    },
    {
      "name": "ScummVM",
      "bundleIdentifier": "org.scummvm.scummvm",
      "developerName": "ScummVM Team",
      "subtitle": "Klasik macera oyunlari motoru",
      "localizedDescription": "Monkey Island, Broken Sword ve klasikler icin acik kaynak oyun motoru.",
      "category": "games",
      "iconURL": "https://i.imgur.com/sSQhbwJ.png",
      "version": "2.6.0",
      "downloadURL": "https://downloads.scummvm.org/frs/scummvm/2.6.0/scummvm-2.6.0-ios.ipa",
      "size": 92033520
    }
  ]
}
"""

private let kSkippedBundleIDs: Set<String> = [
    "com.rileytestut.altstore",
    "com.rileytestut.altstore.beta",
    "com.sidestore.sidestore",
    "com.opa334.trollstore",
    "com.opa334.trollinstallerx"
]

private func isAllowedDownloadURL(_ raw: String?) -> Bool {
    guard let s = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
          !s.isEmpty,
          let u = URL(string: s),
          let scheme = u.scheme?.lowercased(),
          scheme == "https" || scheme == "http",
          let host = u.host?.lowercased(),
          !host.isEmpty else {
        return false
    }
    if host.contains("patreon.com") || host.contains("patreonusercontent.com") {
        return false
    }
    return true
}

private func makeStoreRequest(_ url: URL, timeout: TimeInterval = 30) -> URLRequest {
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
    req.setValue(kHeroUserAgent, forHTTPHeaderField: "User-Agent")
    req.setValue("application/json, application/octet-stream, */*", forHTTPHeaderField: "Accept")
    return req
}

struct AltStoreVersion: Codable {
    let version: String?
    let date: String?
    let downloadURL: String?
    let size: Int64?
    let localizedDescription: String?
}

struct AltStoreRawApp: Codable {
    let name: String
    let bundleIdentifier: String?
    let developerName: String?
    let subtitle: String?
    let localizedDescription: String?
    let category: String?
    let iconURL: String?
    let tintColor: String?
    let version: String?
    let downloadURL: String?
    let size: Int64?
    let versions: [AltStoreVersion]?
}

struct AltStoreFeed: Codable {
    let name: String?
    let apps: [AltStoreRawApp]?
}

struct StoreItem {
    let name: String
    let bundleIdentifier: String
    let developerName: String
    let subtitle: String
    let description: String
    let category: String
    let iconURL: URL?
    let tintHex: String?
    let version: String
    let downloadURL: URL
    let sizeBytes: Int64
    let sourceName: String
    let isCurated: Bool
}

struct RepoSource: Codable, Equatable {
    var name: String
    var url: String
}

enum StoreError: LocalizedError {
    case msg(String)
    var errorDescription: String? {
        if case .msg(let m) = self { return m }
        return nil
    }
}

final class SourceStore {
    static let shared = SourceStore()
    private let defaults = UserDefaults.standard

    static let defaultSources: [RepoSource] = [
        RepoSource(name: "HeroStore \u{2605}", url: "bundled://catalog.json"),
        RepoSource(name: "SideStore Toplulugu", url: "https://community-apps.sidestore.io/sidecommunity.json"),
        RepoSource(name: "Quantum Source", url: "https://quarksources.github.io/quantumsource.json"),
        RepoSource(name: "Provenance EMU", url: "https://provenance-emu.com/apps.json"),
        RepoSource(name: "Kodi Medya", url: "https://24mu13.github.io/altkodi/apps.json"),
        RepoSource(name: "Aidoku", url: "https://raw.githubusercontent.com/Aidoku/Aidoku/altstore/apps.json"),
        RepoSource(name: "Flycast", url: "https://flyinghead.github.io/flycast-builds/altstore.json"),
        RepoSource(name: "AltStore Resmi", url: "https://apps.altstore.io"),
        RepoSource(name: "UTM", url: "https://alt.getutm.app"),
        RepoSource(name: "iSH Shell", url: "https://ish.app/altstore.json"),
        RepoSource(name: "Feather", url: "https://raw.githubusercontent.com/khcrysalis/Feather/main/app-repo.json")
    ]

    var sources: [RepoSource] {
        get {
            if let data = defaults.data(forKey: kSourcesDefaultsKey),
               let arr = try? JSONDecoder().decode([RepoSource].self, from: data),
               !arr.isEmpty {
                return arr
            }
            return Self.defaultSources
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: kSourcesDefaultsKey)
            }
        }
    }

    func resetDefaults() {
        sources = Self.defaultSources
    }
}

// MARK: - Async Icon Cache & Apple-Style Monogram Fallback

final class IconCache {
    static let shared = IconCache()
    private let cache = NSCache<NSString, UIImage>()
    private var inFlight: Set<String> = []
    private let lock = NSLock()
    private lazy var session: URLSession = {
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 10
        cfg.urlCache = URLCache(memoryCapacity: 16 * 1024 * 1024, diskCapacity: 64 * 1024 * 1024)
        return URLSession(configuration: cfg)
    }()

    func placeholder(for item: StoreItem, size: CGFloat = 48) -> UIImage {
        let palette: [UIColor] = [
            UIColor(red: 0.04, green: 0.52, blue: 1.0, alpha: 1),
            UIColor(red: 0.20, green: 0.78, blue: 0.35, alpha: 1),
            UIColor(red: 0.96, green: 0.42, blue: 0.14, alpha: 1),
            UIColor(red: 0.44, green: 0.32, blue: 0.92, alpha: 1),
            UIColor(red: 0.08, green: 0.68, blue: 0.74, alpha: 1)
        ]
        let idx = abs(item.name.hashValue) % palette.count
        let c1 = palette[idx]
        let fmt = UIGraphicsImageRendererFormat()
        fmt.opaque = true
        return UIGraphicsImageRenderer(size: CGSize(width: size, height: size), format: fmt).image { ctx in
            let cg = ctx.cgContext
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            c1.getRed(&r, green: &g, blue: &b, alpha: &a)
            let darker = UIColor(red: max(0, r * 0.62), green: max(0, g * 0.62), blue: max(0, b * 0.62), alpha: 1)
            let colors = [c1.cgColor, darker.cgColor] as CFArray
            if let grad = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) {
                cg.drawLinearGradient(grad, start: .zero, end: CGPoint(x: 0, y: size), options: [])
            }
            let ch = String(item.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(1)).uppercased()
            let font = UIFont.systemFont(ofSize: size * 0.46, weight: .bold)
            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor.white
            ]
            let sz = (ch as NSString).size(withAttributes: attrs)
            (ch as NSString).draw(at: CGPoint(x: (size - sz.width) * 0.5, y: (size - sz.height) * 0.5), withAttributes: attrs)
        }
    }

    func load(url: URL?, completion: @escaping (UIImage?) -> Void) {
        guard let url = url else {
            completion(nil)
            return
        }
        let key = url.absoluteString as NSString
        if let hit = cache.object(forKey: key) {
            completion(hit)
            return
        }
        lock.lock()
        let already = inFlight.contains(url.absoluteString)
        if !already { inFlight.insert(url.absoluteString) }
        lock.unlock()
        if already { return }

        var req = URLRequest(url: url, timeoutInterval: 10)
        req.setValue(kHeroUserAgent, forHTTPHeaderField: "User-Agent")
        session.dataTask(with: req) { data, _, _ in
            var decoded: UIImage?
            if let data = data, let img = UIImage(data: data) {
                let target = CGSize(width: 96, height: 96)
                let fmt = UIGraphicsImageRendererFormat()
                fmt.scale = 1.0
                fmt.opaque = false
                decoded = UIGraphicsImageRenderer(size: target, format: fmt).image { _ in
                    img.draw(in: CGRect(origin: .zero, size: target))
                }
                if let d = decoded {
                    self.cache.setObject(d, forKey: key)
                }
            }
            self.lock.lock()
            self.inFlight.remove(url.absoluteString)
            self.lock.unlock()
            DispatchQueue.main.async {
                completion(decoded)
            }
        }.resume()
    }
}

// MARK: - Streaming ZIP Extractor (EOCD + Central Directory + Compression RAW DEFLATE)

enum ZipExtractor {
    private static func u16(_ d: Data, _ o: Int) -> UInt16 {
        UInt16(d[o]) | (UInt16(d[o + 1]) << 8)
    }

    private static func u32(_ d: Data, _ o: Int) -> UInt32 {
        UInt32(d[o]) | (UInt32(d[o + 1]) << 8) | (UInt32(d[o + 2]) << 16) | (UInt32(d[o + 3]) << 24)
    }

    static func extractIPA(_ ipaURL: URL, to destDir: URL, statusUpdate: ((String) -> Void)? = nil) throws -> URL {
        let data = try Data(contentsOf: ipaURL, options: .mappedIfSafe)
        guard data.count >= 22 else {
            throw StoreError.msg("Gecersiz .ipa (dosya cok kucuk).")
        }

        let searchMin = max(0, data.count - 65557)
        var eocdOffset: Int?
        var scan = data.count - 22
        while scan >= searchMin {
            if data[scan] == 0x50 && data[scan + 1] == 0x4b && data[scan + 2] == 0x05 && data[scan + 3] == 0x06 {
                let cmtLen = Int(u16(data, scan + 20))
                if scan + 22 + cmtLen <= data.count {
                    eocdOffset = scan
                    break
                }
            }
            scan -= 1
        }
        guard let eocd = eocdOffset else {
            throw StoreError.msg("Gecersiz ZIP arsivi (EOCD bulunamadi).")
        }

        let totalEntries = Int(u16(data, eocd + 10))
        let cdOffset = Int(u32(data, eocd + 16))
        guard cdOffset >= 0 && cdOffset < data.count else {
            throw StoreError.msg("ZIP dizini gecersiz.")
        }

        let fm = FileManager.default
        if fm.fileExists(atPath: destDir.path) {
            try? fm.removeItem(at: destDir)
        }
        try fm.createDirectory(at: destDir, withIntermediateDirectories: true)

        var pos = cdOffset
        var parsed = 0
        while parsed < totalEntries && pos + 46 <= data.count {
            guard u32(data, pos) == 0x02014b50 else { break }
            let method = u16(data, pos + 10)
            let compSize = Int(u32(data, pos + 20))
            let uncompSize = Int(u32(data, pos + 24))
            let fnLen = Int(u16(data, pos + 28))
            let exLen = Int(u16(data, pos + 30))
            let cmtLen = Int(u16(data, pos + 32))
            let lfhOffset = Int(u32(data, pos + 42))

            guard pos + 46 + fnLen <= data.count else { break }
            let nameSlice = data.subdata(in: (pos + 46)..<(pos + 46 + fnLen))
            let name = String(data: nameSlice, encoding: .utf8) ?? String(data: nameSlice, encoding: .isoLatin1) ?? ""
            pos += 46 + fnLen + exLen + cmtLen
            parsed += 1

            if name.isEmpty || name.hasPrefix("/") || name.split(separator: "/").contains("..") {
                continue
            }
            if !name.hasPrefix("Payload/") {
                continue
            }

            let outURL = destDir.appendingPathComponent(name)
            if name.hasSuffix("/") {
                try fm.createDirectory(at: outURL, withIntermediateDirectories: true)
                continue
            }

            try fm.createDirectory(at: outURL.deletingLastPathComponent(), withIntermediateDirectories: true)

            if uncompSize == 0 {
                fm.createFile(atPath: outURL.path, contents: Data())
                continue
            }

            guard lfhOffset >= 0 && lfhOffset + 30 <= data.count, u32(data, lfhOffset) == 0x04034b50 else {
                throw StoreError.msg("Bozuk ZIP yerel basligi: \(name)")
            }
            let lfhFnLen = Int(u16(data, lfhOffset + 26))
            let lfhExLen = Int(u16(data, lfhOffset + 28))
            let payloadStart = lfhOffset + 30 + lfhFnLen + lfhExLen
            let payloadEnd = payloadStart + compSize
            guard payloadStart >= 0 && payloadEnd <= data.count else {
                throw StoreError.msg("Bozuk ZIP veri siniri: \(name)")
            }

            if parsed % 40 == 0 {
                statusUpdate?("Arsiv aciliyor (\(parsed)/\(totalEntries))...")
            }

            fm.createFile(atPath: outURL.path, contents: nil)
            let fh = try FileHandle(forWritingTo: outURL)
            defer { try? fh.close() }

            if method == 0 {
                var off = payloadStart
                let chunkLimit = 262_144
                while off < payloadEnd {
                    let end = min(off + chunkLimit, payloadEnd)
                    try fh.write(contentsOf: data.subdata(in: off..<end))
                    off = end
                }
            } else if method == 8 {
                let compSlice = data.subdata(in: payloadStart..<payloadEnd)
                if compSlice.isEmpty { continue }
                let streamPtr = UnsafeMutablePointer<compression_stream>.allocate(capacity: 1)
                memset(streamPtr, 0, MemoryLayout<compression_stream>.size)
                guard compression_stream_init(streamPtr, COMPRESSION_STREAM_DECODE, COMPRESSION_ZLIB) != COMPRESSION_STATUS_ERROR else {
                    streamPtr.deallocate()
                    throw StoreError.msg("Deflate akisi baslatilamadi.")
                }
                defer {
                    compression_stream_destroy(streamPtr)
                    streamPtr.deallocate()
                }
                let dstCap = 131_072
                let dstBuf = UnsafeMutablePointer<UInt8>.allocate(capacity: dstCap)
                defer { dstBuf.deallocate() }

                try compSlice.withUnsafeBytes { rawSrc in
                    guard let base = rawSrc.bindMemory(to: UInt8.self).baseAddress else {
                        throw StoreError.msg("ZIP okuma hatasi.")
                    }
                    streamPtr.pointee.src_ptr = base
                    streamPtr.pointee.src_size = compSlice.count
                    while true {
                        streamPtr.pointee.dst_ptr = dstBuf
                        streamPtr.pointee.dst_size = dstCap
                        let status = compression_stream_process(streamPtr, Int32(COMPRESSION_STREAM_FINALIZE.rawValue))
                        let produced = dstCap - streamPtr.pointee.dst_size
                        if produced > 0 {
                            let chunk = Data(bytesNoCopy: dstBuf, count: produced, deallocator: .none)
                            try fh.write(contentsOf: chunk)
                        }
                        if status == COMPRESSION_STATUS_END { break }
                        if status == COMPRESSION_STATUS_ERROR {
                            throw StoreError.msg("ZIP acma hatasi: \(name)")
                        }
                    }
                }
            } else {
                throw StoreError.msg("Desteklenmeyen ZIP sikistirma yontemi (\(method)): \(name)")
            }
        }

        let payloadDir = destDir.appendingPathComponent("Payload")
        let items = (try? fm.contentsOfDirectory(at: payloadDir, includingPropertiesForKeys: nil)) ?? []
        guard let appURL = items.first(where: { $0.pathExtension.lowercased() == "app" }) else {
            throw StoreError.msg(".ipa icinde Payload/*.app paketi bulunamadi.")
        }
        return appURL
    }
}

// MARK: - Mach-O Validator & Pure-Swift AdHocSigner

enum AdHocSigner {
    private static let kMachO64Magic: UInt32 = 0xfeedfacf
    private static let kMachO32Magic: UInt32 = 0xfeedface
    private static let kFatMagicBE: UInt32 = 0xcafebabe
    private static let kFat64MagicBE: UInt32 = 0xcafebabf
    private static let kCPUTypeArm64: UInt32 = 0x0100000c
    private static let kLCSegment64: UInt32 = 0x19
    private static let kLCCodeSignature: UInt32 = 0x1d
    private static let kLCEncryptionInfo: UInt32 = 0x21
    private static let kLCEncryptionInfo64: UInt32 = 0x2c

    private static let kCSMagicSuperBlob: UInt32 = 0xfade0cc0
    private static let kCSMagicCodeDirectory: UInt32 = 0xfade0c02
    private static let kCSMagicEntitlements: UInt32 = 0xfade7171

    private static let kEntitlementsXML = """
    <?xml version="1.0" encoding="UTF-8"?>
    <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    <plist version="1.0">
    <dict>
    \t<key>com.apple.private.security.no-container</key>
    \t<true/>
    \t<key>com.apple.private.security.no-sandbox</key>
    \t<true/>
    </dict>
    </plist>
    """

    private static func rU32LE(_ b: [UInt8], _ o: Int) -> UInt32 {
        UInt32(b[o]) | (UInt32(b[o + 1]) << 8) | (UInt32(b[o + 2]) << 16) | (UInt32(b[o + 3]) << 24)
    }

    private static func rU64LE(_ b: [UInt8], _ o: Int) -> UInt64 {
        UInt64(rU32LE(b, o)) | (UInt64(rU32LE(b, o + 4)) << 32)
    }

    private static func rU32BE(_ b: [UInt8], _ o: Int) -> UInt32 {
        (UInt32(b[o]) << 24) | (UInt32(b[o + 1]) << 16) | (UInt32(b[o + 2]) << 8) | UInt32(b[o + 3])
    }

    private static func rU64BE(_ b: [UInt8], _ o: Int) -> UInt64 {
        (UInt64(rU32BE(b, o)) << 32) | UInt64(rU32BE(b, o + 4))
    }

    private static func wU32LE(_ b: inout [UInt8], _ o: Int, _ v: UInt32) {
        b[o] = UInt8(v & 0xff)
        b[o + 1] = UInt8((v >> 8) & 0xff)
        b[o + 2] = UInt8((v >> 16) & 0xff)
        b[o + 3] = UInt8((v >> 24) & 0xff)
    }

    private static func wU64LE(_ b: inout [UInt8], _ o: Int, _ v: UInt64) {
        wU32LE(&b, o, UInt32(v & 0xffffffff))
        wU32LE(&b, o + 4, UInt32((v >> 32) & 0xffffffff))
    }

    private static func appendU32BE(_ out: inout [UInt8], _ v: UInt32) {
        out.append(UInt8((v >> 24) & 0xff))
        out.append(UInt8((v >> 16) & 0xff))
        out.append(UInt8((v >> 8) & 0xff))
        out.append(UInt8(v & 0xff))
    }

    private static func appendU64BE(_ out: inout [UInt8], _ v: UInt64) {
        appendU32BE(&out, UInt32((v >> 32) & 0xffffffff))
        appendU32BE(&out, UInt32(v & 0xffffffff))
    }

    private static func sha256(_ bytes: ArraySlice<UInt8>) -> [UInt8] {
        var digest = [UInt8](repeating: 0, count: Int(CC_SHA256_DIGEST_LENGTH))
        bytes.withUnsafeBufferPointer { ptr in
            _ = CC_SHA256(ptr.baseAddress, CC_LONG(ptr.count), &digest)
        }
        return digest
    }

    private static func isMachOHeader(_ bytes: [UInt8]) -> Bool {
        guard bytes.count >= 32 else { return false }
        let le = rU32LE(bytes, 0)
        let be = rU32BE(bytes, 0)
        return le == kMachO64Magic || le == kMachO32Magic || be == kFatMagicBE || be == kFat64MagicBE
    }

    private static func extractArm64ThinSlice(_ raw: [UInt8]) throws -> [UInt8] {
        guard raw.count >= 32 else {
            throw StoreError.msg("Mach-O dosyasi cok kucuk.")
        }
        let be = rU32BE(raw, 0)
        if be == kFatMagicBE {
            let nfat = Int(rU32BE(raw, 4))
            for i in 0..<nfat {
                let ao = 8 + i * 20
                guard ao + 20 <= raw.count else { break }
                if rU32BE(raw, ao) == kCPUTypeArm64 {
                    let off = Int(rU32BE(raw, ao + 8))
                    let sz = Int(rU32BE(raw, ao + 12))
                    guard off >= 0 && off + sz <= raw.count else { continue }
                    return Array(raw[off..<(off + sz)])
                }
            }
            throw StoreError.msg("Evrensel (FAT) ikili dosyada arm64 dilimi yok.")
        } else if be == kFat64MagicBE {
            let nfat = Int(rU32BE(raw, 4))
            for i in 0..<nfat {
                let ao = 8 + i * 32
                guard ao + 32 <= raw.count else { break }
                if rU32BE(raw, ao) == kCPUTypeArm64 {
                    let off = Int(rU64BE(raw, ao + 8))
                    let sz = Int(rU64BE(raw, ao + 16))
                    guard off >= 0 && off + sz <= raw.count else { continue }
                    return Array(raw[off..<(off + sz)])
                }
            }
            throw StoreError.msg("FAT64 ikili dosyada arm64 dilimi yok.")
        }
        guard rU32LE(raw, 0) == kMachO64Magic, rU32LE(raw, 4) == kCPUTypeArm64 else {
            throw StoreError.msg("Uygulama arm64 (64-bit) degil.")
        }
        return raw
    }

    static func signFile(at fileURL: URL, identifier: String, checkFairPlay: Bool) throws {
        let rawData = try Data(contentsOf: fileURL)
        var bytes = try extractArm64ThinSlice([UInt8](rawData))
        guard bytes.count >= 32 else {
            throw StoreError.msg("Gecersiz arm64 Mach-O.")
        }

        let filetype = rU32LE(bytes, 12)
        let ncmds = Int(rU32LE(bytes, 16))
        let sizeofcmds = Int(rU32LE(bytes, 20))
        guard 32 + sizeofcmds <= bytes.count else {
            throw StoreError.msg("Mach-O yukleme komutlari bozuk.")
        }

        var off = 32
        var linkeditCmdOff: Int?
        var linkeditFileOff: UInt64 = 0
        var textFileOff: UInt64?
        var textFileSize: UInt64 = 0
        var csCmdOff: Int?
        var csOff: Int = 0
        var csSz: Int = 0
        var minSecFileOff = bytes.count

        for _ in 0..<ncmds {
            guard off + 8 <= 32 + sizeofcmds else { break }
            let cmd = rU32LE(bytes, off)
            let cmdsize = Int(rU32LE(bytes, off + 4))
            guard cmdsize >= 8 && off + cmdsize <= 32 + sizeofcmds else { break }

            if (cmd == kLCEncryptionInfo || cmd == kLCEncryptionInfo64) && off + 20 <= bytes.count {
                let cryptid = rU32LE(bytes, off + 16)
                if checkFairPlay && cryptid != 0 {
                    throw StoreError.msg("App Store FairPlay DRM ile sifreli uygulama yuklenemez.")
                }
            } else if cmd == kLCSegment64 && cmdsize >= 72 {
                let segNameBytes = bytes[(off + 8)..<(off + 24)].prefix { $0 != 0 }
                let segName = String(bytes: segNameBytes, encoding: .ascii) ?? ""
                let fileoff = rU64LE(bytes, off + 40)
                let filesize = rU64LE(bytes, off + 48)
                let nsects = Int(rU32LE(bytes, off + 64))
                if segName == "__LINKEDIT" {
                    linkeditCmdOff = off
                    linkeditFileOff = fileoff
                } else if segName == "__TEXT" {
                    textFileOff = fileoff
                    textFileSize = filesize
                }
                var so = off + 72
                for _ in 0..<nsects {
                    guard so + 80 <= off + cmdsize else { break }
                    let sOff = Int(rU32LE(bytes, so + 48))
                    if sOff > 0 && sOff < minSecFileOff {
                        minSecFileOff = sOff
                    }
                    so += 80
                }
            } else if cmd == kLCCodeSignature && cmdsize >= 16 {
                csCmdOff = off
                csOff = Int(rU32LE(bytes, off + 8))
                csSz = Int(rU32LE(bytes, off + 12))
            }
            off += cmdsize
        }

        guard let leOff = linkeditCmdOff, let txtOff = textFileOff else {
            throw StoreError.msg("Mach-O __TEXT/__LINKEDIT bolumleri eksik: \(fileURL.lastPathComponent)")
        }

        if let existingCS = csCmdOff,
           csOff >= Int(linkeditFileOff),
           csOff <= bytes.count,
           csOff + csSz >= bytes.count - 32 {
            bytes.removeSubrange(csOff..<bytes.count)
            csCmdOff = existingCS
        } else if csCmdOff == nil {
            guard minSecFileOff >= 32 + sizeofcmds + 16 else {
                throw StoreError.msg("Mach-O basliginda LC_CODE_SIGNATURE icin bosluk yok: \(fileURL.lastPathComponent)")
            }
            let newCmdOff = 32 + sizeofcmds
            wU32LE(&bytes, newCmdOff, kLCCodeSignature)
            wU32LE(&bytes, newCmdOff + 4, 16)
            wU32LE(&bytes, newCmdOff + 8, 0)
            wU32LE(&bytes, newCmdOff + 12, 0)
            wU32LE(&bytes, 16, UInt32(ncmds + 1))
            wU32LE(&bytes, 20, UInt32(sizeofcmds + 16))
            csCmdOff = newCmdOff
        }

        while bytes.count % 16 != 0 {
            bytes.append(0)
        }
        let codeLimit = bytes.count
        guard let targetCSCmdOff = csCmdOff else {
            throw StoreError.msg("Kod imza komutu hazirlanamadi.")
        }

        let entXML = [UInt8](kEntitlementsXML.utf8)
        var entBlob: [UInt8] = []
        entBlob.reserveCapacity(8 + entXML.count)
        appendU32BE(&entBlob, kCSMagicEntitlements)
        appendU32BE(&entBlob, UInt32(8 + entXML.count))
        entBlob.append(contentsOf: entXML)
        let entHash = sha256(entBlob[...])

        let identBytes = [UInt8](identifier.utf8) + [0]
        let nSpecialSlots = 5
        let pageSize = 4096
        let nCodeSlots = (codeLimit + pageSize - 1) / pageSize
        let hashOffset = 88 + identBytes.count + nSpecialSlots * 32
        let cdLen = hashOffset + nCodeSlots * 32
        let sbHeaderLen = 12 + 2 * 8
        let sbLen = sbHeaderLen + cdLen + entBlob.count
        let csPaddedLen = (sbLen + 15) & ~15

        let newLEFileSize = UInt64(codeLimit + csPaddedLen) - linkeditFileOff
        let newLEVmSize = (newLEFileSize + 0x3fff) & ~UInt64(0x3fff)
        wU64LE(&bytes, leOff + 32, newLEVmSize)
        wU64LE(&bytes, leOff + 48, newLEFileSize)
        wU32LE(&bytes, targetCSCmdOff + 8, UInt32(codeLimit))
        wU32LE(&bytes, targetCSCmdOff + 12, UInt32(csPaddedLen))

        var cd: [UInt8] = []
        cd.reserveCapacity(cdLen)
        appendU32BE(&cd, kCSMagicCodeDirectory)
        appendU32BE(&cd, UInt32(cdLen))
        appendU32BE(&cd, 0x00020400)
        appendU32BE(&cd, 0x00000002)
        appendU32BE(&cd, UInt32(hashOffset))
        appendU32BE(&cd, 88)
        appendU32BE(&cd, UInt32(nSpecialSlots))
        appendU32BE(&cd, UInt32(nCodeSlots))
        appendU32BE(&cd, UInt32(codeLimit))
        cd.append(32)
        cd.append(2)
        cd.append(0)
        cd.append(12)
        appendU32BE(&cd, 0)
        appendU32BE(&cd, 0)
        appendU32BE(&cd, 0)
        appendU32BE(&cd, 0)
        appendU64BE(&cd, 0)
        appendU64BE(&cd, txtOff)
        appendU64BE(&cd, textFileSize)
        appendU64BE(&cd, filetype == 2 ? 1 : 0)
        cd.append(contentsOf: identBytes)
        cd.append(contentsOf: entHash)
        cd.append(contentsOf: repeatElement(UInt8(0), count: 4 * 32))
        for p in 0..<nCodeSlots {
            let start = p * pageSize
            let end = min(start + pageSize, codeLimit)
            cd.append(contentsOf: sha256(bytes[start..<end]))
        }

        var sb: [UInt8] = []
        sb.reserveCapacity(csPaddedLen)
        appendU32BE(&sb, kCSMagicSuperBlob)
        appendU32BE(&sb, UInt32(sbLen))
        appendU32BE(&sb, 2)
        appendU32BE(&sb, 0)
        appendU32BE(&sb, UInt32(sbHeaderLen))
        appendU32BE(&sb, 5)
        appendU32BE(&sb, UInt32(sbHeaderLen + cd.count))
        sb.append(contentsOf: cd)
        sb.append(contentsOf: entBlob)
        while sb.count < csPaddedLen {
            sb.append(0)
        }

        bytes.append(contentsOf: sb)
        try Data(bytes).write(to: fileURL, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fileURL.path)
    }

    static func prepareAndSignAppBundle(_ appURL: URL, defaultIdentifier: String) throws -> (execName: String, bundleID: String) {
        let infoURL = appURL.appendingPathComponent("Info.plist")
        guard let infoData = try? Data(contentsOf: infoURL),
              let plist = try? PropertyListSerialization.propertyList(from: infoData, format: nil) as? [String: Any],
              let exec = plist["CFBundleExecutable"] as? String, !exec.isEmpty else {
            throw StoreError.msg("Paket icinde gecerli Info.plist / CFBundleExecutable bulunamadi.")
        }
        let bundleID = (plist["CFBundleIdentifier"] as? String) ?? defaultIdentifier
        let mainBin = appURL.appendingPathComponent(exec)
        guard FileManager.default.fileExists(atPath: mainBin.path) else {
            throw StoreError.msg("Ana calistirilabilir dosya bulunamadi: \(exec)")
        }

        try signFile(at: mainBin, identifier: bundleID, checkFairPlay: true)

        let fm = FileManager.default
        if let e = fm.enumerator(at: appURL, includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey]) {
            while let obj = e.nextObject() as? URL {
                if obj.path == mainBin.path { continue }
                let rv = try? obj.resourceValues(forKeys: [.isRegularFileKey, .isSymbolicLinkKey])
                guard rv?.isSymbolicLink != true, rv?.isRegularFile == true else { continue }
                let ext = obj.pathExtension.lowercased()
                let isFrameworkBin = obj.path.contains("/Frameworks/") || obj.path.contains("/PlugIns/")
                guard ext == "dylib" || isFrameworkBin else { continue }
                guard let fh = try? FileHandle(forReadingFrom: obj) else { continue }
                let head = (try? fh.read(upToCount: 4)) ?? Data()
                try? fh.close()
                guard head.count == 4, isMachOHeader([UInt8](head)) else { continue }
                let subID = "\(bundleID).\(obj.deletingPathExtension().lastPathComponent)"
                try signFile(at: obj, identifier: subID, checkFairPlay: true)
            }
        }
        return (exec, bundleID)
    }
}

// MARK: - Queue Helper

enum QueueHelper {
    static func queueAppInstall(appURL: URL, name: String) throws -> String {
        let fm = FileManager.default
        try fm.createDirectory(atPath: kInstallDir, withIntermediateDirectories: true)
        let target = URL(fileURLWithPath: kInstallDir).appendingPathComponent(appURL.lastPathComponent)
        if fm.fileExists(atPath: target.path) {
            try fm.removeItem(at: target)
        }
        try fm.copyItem(at: appURL, to: target)
        try Data("herostore\n".utf8).write(to: target.appendingPathComponent(kAppMark), options: .atomic)
        try? fm.removeItem(atPath: kStatusFile)
        try Data("\(name)\n".utf8).write(to: URL(fileURLWithPath: kReadyFlag), options: .atomic)

        let deadline = Date().addingTimeInterval(25)
        while Date() < deadline {
            if let st = try? String(contentsOfFile: kStatusFile, encoding: .utf8), !st.isEmpty {
                return st.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            Thread.sleep(forTimeInterval: 0.4)
        }
        return "Kuyruga alindi (arka planda kaydedilecek)."
    }

    static func installedApps() -> [(dir: String, title: String, bundleID: String, version: String)] {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(atPath: "/Applications")) ?? []
        var out: [(String, String, String, String)] = []
        for item in items.sorted() where item.hasSuffix(".app") {
            let dir = "/Applications/\(item)"
            let owned = fm.fileExists(atPath: "\(dir)/\(kAppMark)")
            guard owned else { continue }
            var title = String(item.dropLast(4))
            var bid = "-"
            var ver = "-"
            if let data = try? Data(contentsOf: URL(fileURLWithPath: "\(dir)/Info.plist")),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                title = (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String) ?? title
                bid = (plist["CFBundleIdentifier"] as? String) ?? bid
                ver = (plist["CFBundleShortVersionString"] as? String) ?? ver
            }
            out.append((item, title, bid, ver))
        }
        return out
    }

    static func queueUninstall(appDirName: String) throws -> String {
        try FileManager.default.createDirectory(atPath: kQueueDir, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(atPath: kStatusFile)
        try Data("\(appDirName)\n".utf8).write(to: URL(fileURLWithPath: kRemoveFile), options: .atomic)
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline {
            if let st = try? String(contentsOfFile: kStatusFile, encoding: .utf8), !st.isEmpty {
                return st.trimmingCharacters(in: .whitespacesAndNewlines)
            }
            Thread.sleep(forTimeInterval: 0.35)
        }
        return "Kaldirma kuyruga alindi."
    }

    static func triggerCleanReboot() {
        try? FileManager.default.createDirectory(atPath: kQueueDir, withIntermediateDirectories: true)
        try? Data("reboot\n".utf8).write(to: URL(fileURLWithPath: kPowerFile), options: .atomic)
    }
}

// MARK: - Live Progress Download Delegate

final class IPADownloader: NSObject, URLSessionDownloadDelegate {
    private let onProgress: (Int64, Int64) -> Void
    private let onFinish: (Result<URL, Error>) -> Void
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var settled = false

    init(onProgress: @escaping (Int64, Int64) -> Void, onFinish: @escaping (Result<URL, Error>) -> Void) {
        self.onProgress = onProgress
        self.onFinish = onFinish
    }

    func start(url: URL) {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 30
        cfg.timeoutIntervalForResource = 1200
        let s = URLSession(configuration: cfg, delegate: self, delegateQueue: nil)
        session = s
        let t = s.downloadTask(with: makeStoreRequest(url, timeout: 60))
        task = t
        t.resume()
    }

    func cancel() {
        task?.cancel()
        session?.invalidateAndCancel()
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        DispatchQueue.main.async {
            self.onProgress(totalBytesWritten, totalBytesExpectedToWrite)
        }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        if let http = downloadTask.response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
            settled = true
            let host = downloadTask.currentRequest?.url?.host ?? "sunucu"
            session.finishTasksAndInvalidate()
            DispatchQueue.main.async {
                self.onFinish(.failure(StoreError.msg("Indirme reddedildi (HTTP \(http.statusCode)): \(host)")))
            }
            return
        }
        let tmp = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hs-\(UUID().uuidString).ipa")
        do {
            if FileManager.default.fileExists(atPath: tmp.path) {
                try FileManager.default.removeItem(at: tmp)
            }
            try FileManager.default.copyItem(at: location, to: tmp)
            settled = true
            session.finishTasksAndInvalidate()
            DispatchQueue.main.async {
                self.onFinish(.success(tmp))
            }
        } catch {
            settled = true
            session.finishTasksAndInvalidate()
            DispatchQueue.main.async {
                self.onFinish(.failure(error))
            }
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard !settled else { return }
        settled = true
        session.finishTasksAndInvalidate()
        DispatchQueue.main.async {
            self.onFinish(.failure(error ?? StoreError.msg("Indirme yarida kesildi.")))
        }
    }
}

// MARK: - App Store UI Components

final class AppStoreCell: UITableViewCell {
    let iconView = UIImageView()
    let titleLabel = UILabel()
    let subtitleLabel = UILabel()
    let metaLabel = UILabel()
    let getBadge = UILabel()

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)

        iconView.contentMode = .scaleAspectFill
        iconView.layer.cornerRadius = 11
        iconView.layer.cornerCurve = .continuous
        iconView.clipsToBounds = true
        iconView.translatesAutoresizingMaskIntoConstraints = false

        titleLabel.font = .systemFont(ofSize: 16, weight: .semibold)
        titleLabel.numberOfLines = 1

        subtitleLabel.font = .systemFont(ofSize: 13, weight: .regular)
        subtitleLabel.textColor = .secondaryLabel
        subtitleLabel.numberOfLines = 2

        metaLabel.font = .systemFont(ofSize: 11, weight: .medium)
        metaLabel.textColor = .tertiaryLabel
        metaLabel.numberOfLines = 1

        getBadge.text = "YUKLE"
        getBadge.textColor = .systemBlue
        getBadge.backgroundColor = UIColor.systemBlue.withAlphaComponent(0.12)
        getBadge.font = .systemFont(ofSize: 12, weight: .bold)
        getBadge.textAlignment = .center
        getBadge.layer.cornerRadius = 13
        getBadge.clipsToBounds = true
        getBadge.translatesAutoresizingMaskIntoConstraints = false

        let stack = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel, metaLabel])
        stack.axis = .vertical
        stack.spacing = 2
        stack.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(iconView)
        contentView.addSubview(stack)
        contentView.addSubview(getBadge)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 14),
            iconView.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 48),
            iconView.heightAnchor.constraint(equalToConstant: 48),

            getBadge.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -14),
            getBadge.centerYAnchor.constraint(equalTo: contentView.centerYAnchor),
            getBadge.widthAnchor.constraint(equalToConstant: 62),
            getBadge.heightAnchor.constraint(equalToConstant: 26),

            stack.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 12),
            stack.trailingAnchor.constraint(equalTo: getBadge.leadingAnchor, constant: -10),
            stack.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 10),
            stack.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -10)
        ])
    }

    required init?(coder: NSCoder) { fatalError() }
}

final class AppDetailViewController: UIViewController {
    private let item: StoreItem
    private let onInstall: (StoreItem) -> Void

    init(item: StoreItem, onInstall: @escaping (StoreItem) -> Void) {
        self.item = item
        self.onInstall = onInstall
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        navigationItem.largeTitleDisplayMode = .never
        title = item.name

        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor)
        ])

        let content = UIStackView()
        content.axis = .vertical
        content.spacing = 18
        content.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: scroll.topAnchor, constant: 18),
            content.bottomAnchor.constraint(equalTo: scroll.bottomAnchor, constant: -24),
            content.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 18),
            content.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -18)
        ])

        let icon = UIImageView()
        icon.contentMode = .scaleAspectFill
        icon.layer.cornerRadius = 17
        icon.layer.cornerCurve = .continuous
        icon.clipsToBounds = true
        icon.image = IconCache.shared.placeholder(for: item, size: 76)
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 76),
            icon.heightAnchor.constraint(equalToConstant: 76)
        ])
        IconCache.shared.load(url: item.iconURL) { img in
            if let img = img { icon.image = img }
        }

        let nameLbl = UILabel()
        let starPrefix = item.isCurated ? "\u{2605} " : ""
        nameLbl.text = "\(starPrefix)\(item.name)"
        nameLbl.font = .systemFont(ofSize: 22, weight: .bold)
        nameLbl.numberOfLines = 2

        let devLbl = UILabel()
        devLbl.text = item.developerName
        devLbl.font = .systemFont(ofSize: 15, weight: .medium)
        devLbl.textColor = .secondaryLabel

        let btn = UIButton(type: .system)
        btn.setTitle("Indir ve Kur", for: .normal)
        btn.setTitleColor(.white, for: .normal)
        btn.backgroundColor = .systemBlue
        btn.titleLabel?.font = .systemFont(ofSize: 15, weight: .bold)
        btn.layer.cornerRadius = 16
        btn.contentEdgeInsets = UIEdgeInsets(top: 7, left: 18, bottom: 7, right: 18)
        btn.addTarget(self, action: #selector(installTapped), for: .touchUpInside)

        let titleCol = UIStackView(arrangedSubviews: [nameLbl, devLbl, btn])
        titleCol.axis = .vertical
        titleCol.alignment = .leading
        titleCol.spacing = 6

        let headerRow = UIStackView(arrangedSubviews: [icon, titleCol])
        headerRow.axis = .horizontal
        headerRow.alignment = .top
        headerRow.spacing = 14
        content.addArrangedSubview(headerRow)

        let sizeStr = item.sizeBytes > 0 ? String(format: "%.1f MB", Double(item.sizeBytes) / 1_048_576.0) : "Bilinmiyor"
        let infoCard = UILabel()
        infoCard.numberOfLines = 0
        infoCard.font = .systemFont(ofSize: 13, weight: .medium)
        infoCard.textColor = .secondaryLabel
        infoCard.text = "Surum: \(item.version)   •   Boyut: \(sizeStr)\nKaynak: \(item.sourceName)\nPaket: \(item.bundleIdentifier)"
        content.addArrangedSubview(infoCard)

        let sep = UIView()
        sep.backgroundColor = .separator
        sep.translatesAutoresizingMaskIntoConstraints = false
        sep.heightAnchor.constraint(equalToConstant: 0.5).isActive = true
        content.addArrangedSubview(sep)

        let descTitle = UILabel()
        descTitle.text = "Aciklama"
        descTitle.font = .systemFont(ofSize: 17, weight: .semibold)
        content.addArrangedSubview(descTitle)

        let descBody = UILabel()
        descBody.numberOfLines = 0
        descBody.font = .systemFont(ofSize: 15)
        descBody.textColor = .label
        descBody.text = item.description.isEmpty ? item.subtitle : item.description
        content.addArrangedSubview(descBody)
    }

    @objc private func installTapped() {
        onInstall(item)
    }
}

// MARK: - Store Catalog Coordinator & Tabs

final class StoreCoordinator {
    static let shared = StoreCoordinator()
    var items: [StoreItem] = []
    var countBySource: [String: Int] = [:]
    var failedCount = 0
    var onUpdate: (() -> Void)?

    private var activeDownloader: IPADownloader?
    private var isBusy = false

    func reloadAll() {
        let srcs = SourceStore.shared.sources
        let group = DispatchGroup()
        let lock = NSLock()
        var collected: [StoreItem] = []
        var counts: [String: Int] = [:]
        var fails = 0

        if let bundleURL = Bundle.main.url(forResource: "catalog", withExtension: "json"),
           let d = try? Data(contentsOf: bundleURL) {
            let parsed = Self.parseFeed(d, sourceName: "HeroStore \u{2605}", curated: true)
            collected.append(contentsOf: parsed)
            counts["bundled://catalog.json"] = parsed.count
        } else if let d = kCuratedFallbackJSON.data(using: .utf8) {
            let parsed = Self.parseFeed(d, sourceName: "HeroStore \u{2605}", curated: true)
            collected.append(contentsOf: parsed)
            counts["bundled://catalog.json"] = parsed.count
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 14
        let session = URLSession(configuration: cfg)

        for src in srcs where !src.url.hasPrefix("bundled://") {
            guard let url = URL(string: src.url) else { continue }
            group.enter()
            session.dataTask(with: makeStoreRequest(url, timeout: 14)) { data, resp, err in
                defer { group.leave() }
                if err != nil {
                    lock.lock(); fails += 1; lock.unlock()
                    return
                }
                if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    lock.lock(); fails += 1; lock.unlock()
                    return
                }
                guard let data = data else { return }
                let parsed = Self.parseFeed(data, sourceName: src.name, curated: false)
                lock.lock()
                collected.append(contentsOf: parsed)
                counts[src.url] = parsed.count
                lock.unlock()
            }.resume()
        }

        group.notify(queue: .main) {
            session.finishTasksAndInvalidate()
            var seenKeys = Set<String>()
            var dedup: [StoreItem] = []
            let sorted = collected.sorted {
                if $0.isCurated != $1.isCurated { return $0.isCurated && !$1.isCurated }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            for item in sorted {
                let nameKey = item.name.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
                let bidKey = item.bundleIdentifier.lowercased()
                if seenKeys.contains(bidKey) || seenKeys.contains("n:" + nameKey) {
                    continue
                }
                seenKeys.insert(bidKey)
                seenKeys.insert("n:" + nameKey)
                dedup.append(item)
            }
            self.items = dedup
            self.countBySource = counts
            self.failedCount = fails
            self.onUpdate?()
        }
    }

    private static func parseFeed(_ data: Data, sourceName: String, curated: Bool) -> [StoreItem] {
        guard let feed = try? JSONDecoder().decode(AltStoreFeed.self, from: data), let apps = feed.apps else {
            return []
        }
        let sName = sourceName.isEmpty ? (feed.name ?? "Repo") : sourceName
        var items: [StoreItem] = []
        for app in apps {
            let bidRaw = (app.bundleIdentifier?.isEmpty == false)
                ? app.bundleIdentifier!
                : "app.herostore.\(app.name.lowercased().replacingOccurrences(of: " ", with: ""))"
            if kSkippedBundleIDs.contains(bidRaw.lowercased()) { continue }

            var chosenURL: URL?
            var chosenVer = app.version ?? "1.0"
            var chosenSize = app.size ?? 0

            if let versions = app.versions, !versions.isEmpty {
                for v in versions {
                    if isAllowedDownloadURL(v.downloadURL), let u = URL(string: v.downloadURL!) {
                        chosenURL = u
                        chosenVer = v.version ?? chosenVer
                        chosenSize = v.size ?? chosenSize
                        break
                    }
                }
            }
            if chosenURL == nil, isAllowedDownloadURL(app.downloadURL), let u = URL(string: app.downloadURL!) {
                chosenURL = u
            }
            guard let finalURL = chosenURL else { continue }

            let iconURL = (app.iconURL.flatMap { URL(string: $0) })
            items.append(StoreItem(
                name: app.name,
                bundleIdentifier: bidRaw,
                developerName: app.developerName ?? sName,
                subtitle: app.subtitle ?? "",
                description: app.localizedDescription ?? app.subtitle ?? "",
                category: (app.category ?? "other").lowercased(),
                iconURL: iconURL,
                tintHex: app.tintColor,
                version: chosenVer,
                downloadURL: finalURL,
                sizeBytes: chosenSize,
                sourceName: sName,
                isCurated: curated
            ))
        }
        return items
    }

    func install(_ item: StoreItem, from presenter: UIViewController) {
        guard !isBusy else { return }
        isBusy = true

        let progressAlert = UIAlertController(title: "Yukleniyor: \(item.name)", message: "Sunucuya baglaniliyor...", preferredStyle: .alert)
        let dl = IPADownloader(
            onProgress: { written, expected in
                let wMB = String(format: "%.1f", Double(written) / 1_048_576.0)
                if expected > 0 {
                    let pct = Int(min(100, (written * 100) / expected))
                    let eMB = String(format: "%.1f", Double(expected) / 1_048_576.0)
                    progressAlert.message = "%\(pct)  (\(wMB) MB / \(eMB) MB)"
                } else {
                    progressAlert.message = "\(wMB) MB indirildi..."
                }
            },
            onFinish: { result in
                switch result {
                case .failure(let err):
                    self.isBusy = false
                    self.activeDownloader = nil
                    progressAlert.dismiss(animated: true) {
                        Self.showMsg(on: presenter, title: "Indirme Hatasi", message: err.localizedDescription)
                    }
                case .success(let tmpIPA):
                    progressAlert.message = "Arsiv aciliyor..."
                    DispatchQueue.global(qos: .userInitiated).async {
                        let workDir = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("hs-work-\(UUID().uuidString)")
                        defer {
                            try? FileManager.default.removeItem(at: tmpIPA)
                            try? FileManager.default.removeItem(at: workDir)
                        }
                        do {
                            let appURL = try ZipExtractor.extractIPA(tmpIPA, to: workDir) { msg in
                                DispatchQueue.main.async { progressAlert.message = msg }
                            }
                            DispatchQueue.main.async {
                                progressAlert.message = "iOS 16 icin imzalaniyor (no-sandbox)..."
                            }
                            let info = try AdHocSigner.prepareAndSignAppBundle(appURL, defaultIdentifier: item.bundleIdentifier)
                            DispatchQueue.main.async {
                                progressAlert.message = "LaunchServices kuyruguna gonderiliyor..."
                            }
                            let statusMsg = try QueueHelper.queueAppInstall(appURL: appURL, name: info.execName)
                            DispatchQueue.main.async {
                                self.isBusy = false
                                self.activeDownloader = nil
                                progressAlert.dismiss(animated: true) {
                                    let doneAlert = UIAlertController(
                                        title: "Kurulum Hazir: \(item.name)",
                                        message: "\(statusMsg)\n\nAna ekranda hemen gorunmezse cihazi yeniden baslatin.",
                                        preferredStyle: .alert
                                    )
                                    doneAlert.addAction(UIAlertAction(title: "Tamam", style: .cancel))
                                    doneAlert.addAction(UIAlertAction(title: "Simdi Yeniden Baslat", style: .default) { _ in
                                        QueueHelper.triggerCleanReboot()
                                    })
                                    presenter.present(doneAlert, animated: true)
                                }
                            }
                        } catch {
                            DispatchQueue.main.async {
                                self.isBusy = false
                                self.activeDownloader = nil
                                progressAlert.dismiss(animated: true) {
                                    Self.showMsg(on: presenter, title: "Kurulum Hatasi", message: error.localizedDescription)
                                }
                            }
                        }
                    }
                }
            }
        )
        progressAlert.addAction(UIAlertAction(title: "Iptal", style: .cancel) { _ in
            dl.cancel()
            self.isBusy = false
            self.activeDownloader = nil
        })
        activeDownloader = dl
        presenter.present(progressAlert, animated: true) {
            dl.start(url: item.downloadURL)
        }
    }

    static func showMsg(on vc: UIViewController, title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        vc.present(a, animated: true)
    }
}

final class StoreViewController: UITableViewController, UISearchResultsUpdating {
    private var filteredItems: [StoreItem] = []
    private let searchController = UISearchController(searchResultsController: nil)
    private let segment = UISegmentedControl(items: ["Tumu", "\u{2605}", "Oyun", "Arac", "Medya"])

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HeroStore"
        tableView.register(AppStoreCell.self, forCellReuseIdentifier: "appcell")
        tableView.rowHeight = 76

        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Uygulama, emulator, arac ara"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true

        segment.selectedSegmentIndex = 0
        segment.addTarget(self, action: #selector(segmentChanged), for: .valueChanged)
        let headerBox = UIView(frame: CGRect(x: 0, y: 0, width: 320, height: 48))
        segment.translatesAutoresizingMaskIntoConstraints = false
        headerBox.addSubview(segment)
        NSLayoutConstraint.activate([
            segment.leadingAnchor.constraint(equalTo: headerBox.leadingAnchor, constant: 16),
            segment.trailingAnchor.constraint(equalTo: headerBox.trailingAnchor, constant: -16),
            segment.centerYAnchor.constraint(equalTo: headerBox.centerYAnchor)
        ])
        tableView.tableHeaderView = headerBox

        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(refreshTapped))
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(directIPATapped))

        StoreCoordinator.shared.onUpdate = { [weak self] in
            self?.applyFilter()
        }
        StoreCoordinator.shared.reloadAll()
    }

    @objc private func refreshTapped() {
        StoreCoordinator.shared.reloadAll()
    }

    @objc private func segmentChanged() {
        applyFilter()
    }

    func updateSearchResults(for searchController: UISearchController) {
        applyFilter()
    }

    private func matchesCategory(_ item: StoreItem, index: Int) -> Bool {
        switch index {
        case 1: return item.isCurated
        case 2: return item.category.contains("game") || item.category.contains("emu")
        case 3: return item.category.contains("util") || item.category.contains("dev") || item.category.contains("prod") || item.category.contains("jail")
        case 4: return item.category.contains("entertain") || item.category.contains("media") || item.category.contains("book") || item.category.contains("music") || item.category.contains("social")
        default: return true
        }
    }

    private func applyFilter() {
        let q = (searchController.searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let segIdx = segment.selectedSegmentIndex
        filteredItems = StoreCoordinator.shared.items.filter { item in
            guard matchesCategory(item, index: segIdx) else { return false }
            if q.isEmpty { return true }
            return item.name.lowercased().contains(q) ||
                   item.developerName.lowercased().contains(q) ||
                   item.subtitle.lowercased().contains(q) ||
                   item.description.lowercased().contains(q) ||
                   item.bundleIdentifier.lowercased().contains(q)
        }
        tableView.reloadData()
    }

    @objc private func directIPATapped() {
        let a = UIAlertController(title: "Dogrudan .ipa Yukle", message: "Acik kaynak / FairPlay olmayan iOS arm64 .ipa URL girin.", preferredStyle: .alert)
        a.addTextField { $0.placeholder = "https://.../Uygulama.ipa"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Indir ve Kur", style: .default) { _ in
            let txt = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard isAllowedDownloadURL(txt), let u = URL(string: txt) else {
                StoreCoordinator.showMsg(on: self, title: "Gecersiz Adres", message: "Gecerli bir HTTP/HTTPS .ipa URL girin (Patreon haric).")
                return
            }
            let item = StoreItem(
                name: u.deletingPathExtension().lastPathComponent,
                bundleIdentifier: "app.herostore.direct",
                developerName: u.host ?? "URL",
                subtitle: txt, description: txt, category: "utilities",
                iconURL: nil, tintHex: nil, version: "1.0", downloadURL: u, sizeBytes: 0,
                sourceName: "Dogrudan URL", isCurated: false
            )
            StoreCoordinator.shared.install(item, from: self)
        })
        present(a, animated: true)
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        let total = filteredItems.count
        if StoreCoordinator.shared.failedCount > 0 {
            return "Uygulamalar (\(total)) • \(StoreCoordinator.shared.failedCount) depo erisilemedi"
        }
        return "Uygulamalar (\(total))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredItems.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "appcell", for: indexPath) as! AppStoreCell
        let item = filteredItems[indexPath.row]
        let star = item.isCurated ? "\u{2605} " : ""
        let mb = item.sizeBytes > 0 ? String(format: " • %.1f MB", Double(item.sizeBytes) / 1_048_576.0) : ""
        cell.titleLabel.text = "\(star)\(item.name)"
        cell.subtitleLabel.text = item.subtitle.isEmpty ? item.description : item.subtitle
        cell.metaLabel.text = "\(item.developerName) • v\(item.version)\(mb) • \(item.sourceName)"
        cell.iconView.image = IconCache.shared.placeholder(for: item, size: 48)
        let targetID = item.bundleIdentifier
        IconCache.shared.load(url: item.iconURL) { img in
            guard let img = img,
                  let visible = tableView.cellForRow(at: indexPath) as? AppStoreCell,
                  indexPath.row < self.filteredItems.count,
                  self.filteredItems[indexPath.row].bundleIdentifier == targetID else { return }
            visible.iconView.image = img
        }
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = filteredItems[indexPath.row]
        let detail = AppDetailViewController(item: item) { [weak self] target in
            guard let self = self else { return }
            StoreCoordinator.shared.install(target, from: self.navigationController ?? self)
        }
        navigationController?.pushViewController(detail, animated: true)
    }
}

final class InstalledViewController: UITableViewController {
    private var apps: [(dir: String, title: String, bundleID: String, version: String)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Yuklu"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(refreshList))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        refreshList()
    }

    @objc private func refreshList() {
        apps = QueueHelper.installedApps()
        tableView.reloadData()
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        max(1, apps.count)
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "inst") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "inst")
        if apps.isEmpty {
            cell.textLabel?.text = "HeroStore ile yuklenen uygulama yok"
            cell.detailTextLabel?.text = "Magaza sekmesinden uygulama kurabilirsiniz."
            cell.selectionStyle = .none
            return cell
        }
        let app = apps[indexPath.row]
        cell.textLabel?.text = "\(app.title) (v\(app.version))"
        cell.detailTextLabel?.text = "\(app.bundleID) • \(app.dir)"
        cell.selectionStyle = .default
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        guard !apps.isEmpty else { return }
        let app = apps[indexPath.row]
        let protected = ["HeroStore.app", "HeroControl.app", "HeroPhone.app", "HeroReddit.app"]
        if protected.contains(app.dir) {
            StoreCoordinator.showMsg(on: self, title: app.title, message: "Yerlesik sistem uygulamasi kaldirilamaz.")
            return
        }
        let a = UIAlertController(title: "\(app.title) Kaldirilsin mi?", message: app.dir, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Kaldir", style: .destructive) { _ in
            let msg = (try? QueueHelper.queueUninstall(appDirName: app.dir)) ?? "Hata"
            self.refreshList()
            StoreCoordinator.showMsg(on: self, title: "Sonuc", message: msg)
        })
        present(a, animated: true)
    }
}

final class ReposViewController: UITableViewController {
    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Depolar"
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(addRepo))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        tableView.reloadData()
    }

    @objc private func addRepo() {
        let a = UIAlertController(title: "Yeni Repo Ekle (AltStore JSON)", message: nil, preferredStyle: .alert)
        a.addTextField { $0.placeholder = "Kaynak adi" }
        a.addTextField { $0.placeholder = "https://.../apps.json"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Ekle", style: .default) { _ in
            let n = (a.textFields?[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let u = (a.textFields?[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !n.isEmpty, isAllowedDownloadURL(u) else {
                StoreCoordinator.showMsg(on: self, title: "Hata", message: "Gecerli ad ve URL girin.")
                return
            }
            var list = SourceStore.shared.sources
            list.append(RepoSource(name: n, url: u))
            SourceStore.shared.sources = list
            StoreCoordinator.shared.reloadAll()
            self.tableView.reloadData()
        })
        present(a, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? "Bagli Kaynaklar (\(SourceStore.shared.sources.count))" : "Yonetim"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? SourceStore.shared.sources.count : 1
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "repo") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "repo")
        if indexPath.section == 1 {
            cell.textLabel?.text = "Varsayilan 11 Depoya Sifirla"
            cell.textLabel?.textColor = .systemBlue
            cell.detailTextLabel?.text = "SideStore, Quantum, Provenance, Kodi, Aidoku, Flycast, UTM, iSH..."
            return cell
        }
        let s = SourceStore.shared.sources[indexPath.row]
        let cnt = StoreCoordinator.shared.countBySource[s.url] ?? 0
        cell.textLabel?.text = "\(s.name) (\(cnt))"
        cell.textLabel?.textColor = .label
        cell.detailTextLabel?.text = s.url
        return cell
    }

    override func tableView(_ tableView: UITableView, canEditRowAt indexPath: IndexPath) -> Bool {
        guard indexPath.section == 0 else { return false }
        return !SourceStore.shared.sources[indexPath.row].url.hasPrefix("bundled://")
    }

    override func tableView(_ tableView: UITableView, commit editingStyle: UITableViewCell.EditingStyle, forRowAt indexPath: IndexPath) {
        guard editingStyle == .delete, indexPath.section == 0 else { return }
        var list = SourceStore.shared.sources
        if indexPath.row < list.count {
            list.remove(at: indexPath.row)
            SourceStore.shared.sources = list
            StoreCoordinator.shared.reloadAll()
            tableView.reloadData()
        }
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        if indexPath.section == 1 {
            SourceStore.shared.resetDefaults()
            StoreCoordinator.shared.reloadAll()
            tableView.reloadData()
        }
    }
}

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication,
                     didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let storeNav = UINavigationController(rootViewController: StoreViewController(style: .insetGrouped))
        storeNav.navigationBar.prefersLargeTitles = true
        storeNav.tabBarItem = UITabBarItem(title: "Magaza", image: UIImage(systemName: "square.and.arrow.down"), tag: 0)

        let instNav = UINavigationController(rootViewController: InstalledViewController(style: .insetGrouped))
        instNav.navigationBar.prefersLargeTitles = true
        instNav.tabBarItem = UITabBarItem(title: "Yuklu", image: UIImage(systemName: "square.grid.2x2"), tag: 1)

        let reposNav = UINavigationController(rootViewController: ReposViewController(style: .insetGrouped))
        reposNav.navigationBar.prefersLargeTitles = true
        reposNav.tabBarItem = UITabBarItem(title: "Depolar", image: UIImage(systemName: "tray.full"), tag: 2)

        let tabs = UITabBarController()
        tabs.viewControllers = [storeNav, instNav, reposNav]

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = tabs
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

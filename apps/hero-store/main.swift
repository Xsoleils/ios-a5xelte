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
private let kSourcesDefaultsKey = "herostore.sources.v2"

private let kCuratedFallbackJSON = """
{
  "name": "HeroStore Secme Uygulamalar",
  "identifier": "io.github.xsoleils.herostore.catalog",
  "apps": [
    {
      "name": "Delta",
      "bundleIdentifier": "com.rileytestut.Delta",
      "developerName": "Riley Testut",
      "subtitle": "Retro oyun konsolu emulatorsu (NES, SNES, GBA, NDS, N64)",
      "localizedDescription": "Nintendo DS, GBA, SNES, NES ve N64 oyunlarini iOS uzerinde calistiran acik kaynak emulator.",
      "category": "games",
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
      "version": "5.0.9",
      "downloadURL": "https://github.com/utmapp/UTM/releases/download/v5.0.9-2/UTM-SE.ipa",
      "size": 237418770
    },
    {
      "name": "RetroArch",
      "bundleIdentifier": "com.libretro.RetroArch",
      "developerName": "Libretro",
      "subtitle": "Coklu retro konsol emulatorsu",
      "localizedDescription": "Libretro cekirdekleri ile onlarca klasik konsolu destekleyen acik kaynak emulator.",
      "category": "games",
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
      "version": "1.6",
      "downloadURL": "https://github.com/neoarz/Countdown-App/releases/download/1.6/Countdown.ipa",
      "size": 715711
    },
    {
      "name": "iDOS 2",
      "bundleIdentifier": "com.litchie.idos2",
      "developerName": "Chaoji Li",
      "subtitle": "MS-DOS ve Windows 3.x emulatorsu",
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
      "version": "2.6.0",
      "downloadURL": "https://downloads.scummvm.org/frs/scummvm/2.6.0/scummvm-2.6.0-ios.ipa",
      "size": 92033520
    }
  ]
}
"""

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
        RepoSource(name: "HeroStore Secme", url: "bundled://catalog.json"),
        RepoSource(name: "SideStore Toplulugu", url: "https://community-apps.sidestore.io/sidecommunity.json"),
        RepoSource(name: "AltStore Resmi", url: "https://apps.altstore.io"),
        RepoSource(name: "UTM", url: "https://alt.getutm.app"),
        RepoSource(name: "iSH Shell", url: "https://ish.app/altstore.json")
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

        // Locate End of Central Directory (0x06054b50) from tail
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
                if compSlice.isEmpty {
                    continue
                }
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
                        if status == COMPRESSION_STATUS_END {
                            break
                        }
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

// MARK: - Mach-O Validator & Pure-Swift AdHocSigner (CommonCrypto SHA-256 + no-sandbox entitlements)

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

        // Build Entitlements blob (0xfade7171) + SHA-256 for special slot -5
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

        // Update load commands BEFORE hashing Mach-O pages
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
        appendU32BE(&cd, 0x00020400)         // version
        appendU32BE(&cd, 0x00000002)         // flags: ad-hoc
        appendU32BE(&cd, UInt32(hashOffset))
        appendU32BE(&cd, 88)                 // identOffset
        appendU32BE(&cd, UInt32(nSpecialSlots))
        appendU32BE(&cd, UInt32(nCodeSlots))
        appendU32BE(&cd, UInt32(codeLimit))
        cd.append(32)                        // hashSize
        cd.append(2)                         // hashType = SHA-256
        cd.append(0)                         // platform
        cd.append(12)                        // pageSize = 2^12 = 4096
        appendU32BE(&cd, 0)                  // spare2
        appendU32BE(&cd, 0)                  // scatterOffset
        appendU32BE(&cd, 0)                  // teamOffset
        appendU32BE(&cd, 0)                  // spare3
        appendU64BE(&cd, 0)                  // codeLimit64
        appendU64BE(&cd, txtOff)             // execSegBase
        appendU64BE(&cd, textFileSize)       // execSegLimit
        appendU64BE(&cd, filetype == 2 ? 1 : 0) // CS_EXECSEG_MAIN_BINARY
        cd.append(contentsOf: identBytes)
        cd.append(contentsOf: entHash)       // slot -5
        cd.append(contentsOf: repeatElement(UInt8(0), count: 4 * 32)) // slots -4..-1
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
        appendU32BE(&sb, 0)                  // CSSLOT_CODEDIRECTORY
        appendU32BE(&sb, UInt32(sbHeaderLen))
        appendU32BE(&sb, 5)                  // CSSLOT_ENTITLEMENTS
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

        // Sign embedded dylibs / frameworks so AMFI & dyld accept them without FairPlay/teamID issues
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

// MARK: - Queue Installer & Power Helper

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

    static func installedApps() -> [(dir: String, title: String, bundleID: String, version: String, isSystemManaged: Bool)] {
        let fm = FileManager.default
        let items = (try? fm.contentsOfDirectory(atPath: "/Applications")) ?? []
        var out: [(String, String, String, String, Bool)] = []
        for item in items.sorted() where item.hasSuffix(".app") {
            let dir = "/Applications/\(item)"
            let owned = fm.fileExists(atPath: "\(dir)/\(kAppMark)")
            var title = String(item.dropLast(4))
            var bid = "-"
            var ver = "-"
            if let data = try? Data(contentsOf: URL(fileURLWithPath: "\(dir)/Info.plist")),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] {
                title = (plist["CFBundleDisplayName"] as? String) ?? (plist["CFBundleName"] as? String) ?? title
                bid = (plist["CFBundleIdentifier"] as? String) ?? bid
                ver = (plist["CFBundleShortVersionString"] as? String) ?? ver
            }
            if owned {
                out.append((item, title, bid, ver, true))
            }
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

// MARK: - Store UI

final class StoreViewController: UITableViewController, UISearchResultsUpdating {
    private var allItems: [StoreItem] = []
    private var filteredItems: [StoreItem] = []
    private var isBusy = false
    private var downloader: IPADownloader?
    private let searchController = UISearchController(searchResultsController: nil)
    private var warningBanner: String?

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "HeroStore"
        tableView.rowHeight = UITableView.automaticDimension
        tableView.estimatedRowHeight = 76

        searchController.searchResultsUpdater = self
        searchController.obscuresBackgroundDuringPresentation = false
        searchController.searchBar.placeholder = "Uygulama, gelistirici veya kategori ara"
        navigationItem.searchController = searchController
        navigationItem.hidesSearchBarWhenScrolling = false
        definesPresentationContext = true

        navigationItem.leftBarButtonItem = UIBarButtonItem(barButtonSystemItem: .refresh, target: self, action: #selector(reloadFeeds))
        navigationItem.rightBarButtonItem = UIBarButtonItem(barButtonSystemItem: .add, target: self, action: #selector(showAddMenu))

        reloadFeeds()
    }

    func updateSearchResults(for searchController: UISearchController) {
        applyFilter()
    }

    private func applyFilter() {
        let q = (searchController.searchBar.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty {
            filteredItems = allItems
        } else {
            filteredItems = allItems.filter {
                $0.name.lowercased().contains(q) ||
                $0.developerName.lowercased().contains(q) ||
                $0.subtitle.lowercased().contains(q) ||
                $0.description.lowercased().contains(q) ||
                $0.bundleIdentifier.lowercased().contains(q) ||
                $0.category.lowercased().contains(q)
            }
        }
        tableView.reloadData()
    }

    private static func parseFeed(_ data: Data, sourceName: String, curated: Bool) -> [StoreItem] {
        guard let feed = try? JSONDecoder().decode(AltStoreFeed.self, from: data), let apps = feed.apps else {
            return []
        }
        let sName = feed.name ?? sourceName
        var items: [StoreItem] = []
        for app in apps {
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

            let bid = (app.bundleIdentifier?.isEmpty == false) ? app.bundleIdentifier! : "app.herostore.\(app.name.lowercased().replacingOccurrences(of: " ", with: ""))"
            items.append(StoreItem(
                name: app.name,
                bundleIdentifier: bid,
                developerName: app.developerName ?? sName,
                subtitle: app.subtitle ?? "",
                description: app.localizedDescription ?? app.subtitle ?? "",
                category: app.category ?? "other",
                version: chosenVer,
                downloadURL: finalURL,
                sizeBytes: chosenSize,
                sourceName: sName,
                isCurated: curated
            ))
        }
        return items
    }

    @objc private func reloadFeeds() {
        let srcs = SourceStore.shared.sources
        let group = DispatchGroup()
        let lock = NSLock()
        var collected: [StoreItem] = []
        var failedSources: [String] = []

        // Always load bundled curated catalog synchronously first so UI is responsive even offline
        if let bundleURL = Bundle.main.url(forResource: "catalog", withExtension: "json"),
           let d = try? Data(contentsOf: bundleURL) {
            collected.append(contentsOf: Self.parseFeed(d, sourceName: "Secme Katalog", curated: true))
        } else if let d = kCuratedFallbackJSON.data(using: .utf8) {
            collected.append(contentsOf: Self.parseFeed(d, sourceName: "Secme Katalog", curated: true))
        }

        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 15
        let session = URLSession(configuration: cfg)

        for src in srcs where !src.url.hasPrefix("bundled://") {
            guard let url = URL(string: src.url) else { continue }
            group.enter()
            session.dataTask(with: makeStoreRequest(url, timeout: 15)) { data, resp, err in
                defer { group.leave() }
                if let err = err {
                    lock.lock(); failedSources.append("\(src.name): \(err.localizedDescription)"); lock.unlock()
                    return
                }
                if let http = resp as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    lock.lock(); failedSources.append("\(src.name): HTTP \(http.statusCode)"); lock.unlock()
                    return
                }
                guard let data = data else { return }
                let parsed = Self.parseFeed(data, sourceName: src.name, curated: false)
                lock.lock(); collected.append(contentsOf: parsed); lock.unlock()
            }.resume()
        }

        group.notify(queue: .main) {
            session.finishTasksAndInvalidate()
            var seen = Set<String>()
            var dedup: [StoreItem] = []
            // Prefer curated items first
            let sorted = collected.sorted {
                if $0.isCurated != $1.isCurated { return $0.isCurated && !$1.isCurated }
                return $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            for item in sorted where !seen.contains(item.bundleIdentifier) {
                seen.insert(item.bundleIdentifier)
                dedup.append(item)
            }
            self.allItems = dedup
            self.warningBanner = failedSources.isEmpty ? nil : "Bazi depolar yuklenemedi (cevrimdisi veya zaman asimi): \(failedSources.count)"
            self.applyFilter()
        }
    }

    @objc private func showAddMenu() {
        let sheet = UIAlertController(title: "Kaynak / IPA Ekle", message: nil, preferredStyle: .actionSheet)
        sheet.addAction(UIAlertAction(title: "Dogrudan .ipa URL Yukle", style: .default) { _ in self.promptDirectIPA() })
        sheet.addAction(UIAlertAction(title: "AltStore / SideStore Repo Ekle", style: .default) { _ in self.promptAddRepo() })
        sheet.addAction(UIAlertAction(title: "Kayitli Kaynaklari Yonet", style: .default) { _ in self.showManageRepos() })
        sheet.addAction(UIAlertAction(title: "Varsayilan Kaynaklara Sifirla", style: .destructive) { _ in
            SourceStore.shared.resetDefaults()
            self.reloadFeeds()
        })
        sheet.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        if let pop = sheet.popoverPresentationController {
            pop.barButtonItem = navigationItem.rightBarButtonItem
        }
        present(sheet, animated: true)
    }

    private func promptDirectIPA() {
        let a = UIAlertController(title: ".ipa Adresi", message: "Acik kaynak / imzasiz veya ad-hoc imzali iOS arm64 .ipa URL girin.", preferredStyle: .alert)
        a.addTextField { $0.placeholder = "https://.../Uygulama.ipa"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Indir ve Kur", style: .default) { _ in
            let txt = (a.textFields?.first?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard isAllowedDownloadURL(txt), let u = URL(string: txt) else {
                self.showAlert(title: "Gecersiz Adres", message: "Gecerli bir HTTP/HTTPS .ipa URL girin (Patreon haric).")
                return
            }
            let item = StoreItem(name: u.deletingPathExtension().lastPathComponent, bundleIdentifier: "app.herostore.direct",
                                 developerName: u.host ?? "URL", subtitle: txt, description: txt, category: "utilities",
                                 version: "1.0", downloadURL: u, sizeBytes: 0, sourceName: "Dogrudan URL", isCurated: false)
            self.downloadAndInstall(item)
        })
        present(a, animated: true)
    }

    private func promptAddRepo() {
        let a = UIAlertController(title: "Repo Ekle (AltStore JSON)", message: nil, preferredStyle: .alert)
        a.addTextField { $0.placeholder = "Kaynak adi" }
        a.addTextField { $0.placeholder = "https://.../apps.json"; $0.autocapitalizationType = .none; $0.autocorrectionType = .no }
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Ekle", style: .default) { _ in
            let n = (a.textFields?[0].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let u = (a.textFields?[1].text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !n.isEmpty, isAllowedDownloadURL(u) else {
                self.showAlert(title: "Hata", message: "Gecerli bir ad ve HTTP/HTTPS URL girin.")
                return
            }
            var list = SourceStore.shared.sources
            list.append(RepoSource(name: n, url: u))
            SourceStore.shared.sources = list
            self.reloadFeeds()
        })
        present(a, animated: true)
    }

    private func showManageRepos() {
        let list = SourceStore.shared.sources
        let a = UIAlertController(title: "Kaynaklar", message: "Silmek istediginiz kaynaga dokunun.", preferredStyle: .actionSheet)
        for (idx, s) in list.enumerated() where !s.url.hasPrefix("bundled://") {
            a.addAction(UIAlertAction(title: "Sil: \(s.name)", style: .destructive) { _ in
                var next = SourceStore.shared.sources
                if idx < next.count { next.remove(at: idx) }
                SourceStore.shared.sources = next
                self.reloadFeeds()
            })
        }
        a.addAction(UIAlertAction(title: "Kapat", style: .cancel))
        if let pop = a.popoverPresentationController {
            pop.barButtonItem = navigationItem.rightBarButtonItem
        }
        present(a, animated: true)
    }

    private func downloadAndInstall(_ item: StoreItem) {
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
                    self.downloader = nil
                    progressAlert.dismiss(animated: true) {
                        self.showAlert(title: "Indirme Hatasi", message: err.localizedDescription)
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
                                self.downloader = nil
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
                                    self.present(doneAlert, animated: true)
                                }
                            }
                        } catch {
                            DispatchQueue.main.async {
                                self.isBusy = false
                                self.downloader = nil
                                progressAlert.dismiss(animated: true) {
                                    self.showAlert(title: "Kurulum Hatasi", message: error.localizedDescription)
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
            self.downloader = nil
        })
        downloader = dl
        present(progressAlert, animated: true) {
            dl.start(url: item.downloadURL)
        }
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        if let w = warningBanner {
            return "Uygulamalar (\(filteredItems.count)) • \(w)"
        }
        return "Uygulamalar (\(filteredItems.count))"
    }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        filteredItems.count
    }

    override func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "app") ?? UITableViewCell(style: .subtitle, reuseIdentifier: "app")
        let item = filteredItems[indexPath.row]
        let badge = item.isCurated ? "[Secme] " : ""
        let mb = item.sizeBytes > 0 ? String(format: " • %.1f MB", Double(item.sizeBytes) / 1_048_576.0) : ""
        cell.textLabel?.text = "\(badge)\(item.name) (v\(item.version))"
        cell.textLabel?.font = .systemFont(ofSize: 16, weight: .semibold)
        cell.detailTextLabel?.text = "\(item.developerName) • \(item.subtitle.isEmpty ? item.description : item.subtitle)\(mb)"
        cell.detailTextLabel?.numberOfLines = 2
        cell.detailTextLabel?.textColor = .secondaryLabel
        cell.accessoryType = .disclosureIndicator
        return cell
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt indexPath: IndexPath) {
        tableView.deselectRow(at: indexPath, animated: true)
        let item = filteredItems[indexPath.row]
        let sizeStr = item.sizeBytes > 0 ? String(format: "\nBoyut: %.1f MB", Double(item.sizeBytes) / 1_048_576.0) : ""
        let msg = "\(item.developerName) • v\(item.version)\(sizeStr)\nKaynak: \(item.sourceName)\n\n\(item.description)"
        let a = UIAlertController(title: item.name, message: msg, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Kapat", style: .cancel))
        a.addAction(UIAlertAction(title: "Indir ve Kur", style: .default) { _ in self.downloadAndInstall(item) })
        present(a, animated: true)
    }

    private func showAlert(title: String, message: String) {
        let a = UIAlertController(title: title, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Tamam", style: .default))
        present(a, animated: true)
    }
}

final class InstalledViewController: UITableViewController {
    private var apps: [(dir: String, title: String, bundleID: String, version: String, isSystemManaged: Bool)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Yuklu Uygulamalar"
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
            let a = UIAlertController(title: app.title, message: "Yerlesik sistem araci kaldirilamaz.", preferredStyle: .alert)
            a.addAction(UIAlertAction(title: "Tamam", style: .default))
            present(a, animated: true)
            return
        }
        let a = UIAlertController(title: "\(app.title) Kaldirilsin mi?", message: app.dir, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Iptal", style: .cancel))
        a.addAction(UIAlertAction(title: "Kaldir", style: .destructive) { _ in
            let msg = (try? QueueHelper.queueUninstall(appDirName: app.dir)) ?? "Hata"
            self.refreshList()
            let done = UIAlertController(title: "Sonuc", message: msg, preferredStyle: .alert)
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
        let storeNav = UINavigationController(rootViewController: StoreViewController(style: .insetGrouped))
        storeNav.navigationBar.prefersLargeTitles = true
        storeNav.tabBarItem = UITabBarItem(title: "Magaza", image: UIImage(systemName: "square.and.arrow.down"), tag: 0)

        let instNav = UINavigationController(rootViewController: InstalledViewController(style: .insetGrouped))
        instNav.navigationBar.prefersLargeTitles = true
        instNav.tabBarItem = UITabBarItem(title: "Yuklu", image: UIImage(systemName: "square.grid.2x2"), tag: 1)

        let tabs = UITabBarController()
        tabs.viewControllers = [storeNav, instNav]

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = tabs
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

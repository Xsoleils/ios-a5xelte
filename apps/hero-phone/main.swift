// HeroPhone: Open-source Cellular & Phone test interface for Samsung Galaxy S7 (herolte)
// running iOS 16.7.16 on XNU.
// Provides dialpad, SIPC5 baseband modem diagnostics, cellular status, SMS composer/viewer,
// and raw test terminal bypassing Apple's CommCenter crash loop.
// Compatible with plain arm64 and iOS 16.0+.

import UIKit
import Foundation

// MARK: - Modem Protocol Models
struct ModemState {
    var hardwareConnected: Bool = false
    var powerOn: Bool = false
    var cpCtrlHex: String = "0x0"
    var cpStatHex: String = "0x0"
    var issr0Hex: String = "0x0"
    var issr1Hex: String = "0x0"
    var sbdInfo: String = "Skipped (CP off)"
    var linkUp: Bool = false
    var simState: String = "Not Ready (Safe Probe)"
    var operatorName: String = "Exynos Shannon 335 (Probe)"
    var rat: String = "Safe Probe Mode"
    var rssiDbm: Int = 0
    var bars: Int = 0
    var ipAddress: String = "None (en1 down)"
    var rxPackets: UInt64 = 0
    var txPackets: UInt64 = 0
    var rxBytes: UInt64 = 0
    var txBytes: UInt64 = 0
    var activeCall: String? = nil
    var lastRawStatus: String = ""
}

struct SMSMessage {
    let id: UUID
    let sender: String
    let text: String
    let date: Date
    let isIncoming: Bool
}

// MARK: - Modem Bridge Service
final class ModemBridge {
    static let shared = ModemBridge()
    private var fd: Int32 = -1
    private let modemDevPath = "/dev/herolte_modem"
    private let fallbackDevPath = "/dev/umts_ipc0"

    private(set) var state = ModemState()
    var onStateChanged: ((ModemState) -> Void)?
    var onSmsReceived: ((SMSMessage) -> Void)?
    var onLogMessage: ((String) -> Void)?

    private init() {
        openDevice()
        refreshStatus()
        startMonitoring()
    }

    private func openDevice() {
        fd = open(modemDevPath, O_RDWR | O_NONBLOCK)
        if fd < 0 {
            fd = open(fallbackDevPath, O_RDWR | O_NONBLOCK)
        }
        if fd >= 0 {
            state.hardwareConnected = true
            onLogMessage?("[OK] Opened hardware modem node fd=\(fd)")
        } else {
            state.hardwareConnected = false
            state.simState = "No Device Node (Simulated)"
            state.operatorName = "Simulated (no /dev/herolte_modem)"
            onLogMessage?("[INFO] /dev/herolte_modem not present, running in diagnostic simulation mode.")
        }
    }

    private func startMonitoring() {
        Timer.scheduledTimer(withTimeInterval: 3.0, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            self.refreshStatus()
        }
    }

    private func readDeviceFromStart() -> String? {
        guard fd >= 0 else { return nil }
        var buf = [UInt8](repeating: 0, count: 512)
        let n = pread(fd, &buf, buf.count - 1, 0)
        guard n > 0 else { return nil }
        return String(bytes: buf[0..<n], encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func parseTelemetry(_ line: String) {
        state.lastRawStatus = line
        guard line.hasPrefix("SHANNON 8890 MODEM:") else { return }
        for token in line.split(separator: " ") {
            let parts = token.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = String(parts[0])
            let val = String(parts[1])
            switch key {
            case "PWR":
                state.powerOn = (val == "1")
                state.simState = state.powerOn ? "CP Powered (Safe Probe)" : "CP Powered OFF"
                state.rat = state.powerOn ? "Shannon 335 (Probe)" : "Baseband OFF"
            case "CTRL":
                state.cpCtrlHex = val
            case "STAT":
                state.cpStatHex = val
            case "ISSR0":
                state.issr0Hex = val
            case "ISSR1":
                state.issr1Hex = val
            case "SBD":
                state.sbdInfo = (val == "0x0/0") ? "Not Initialized (0x0/0)" : val
            case "LINK":
                state.linkUp = (val == "1")
                state.ipAddress = state.linkUp ? "en1 Link UP" : "None (en1 down, Wi-Fi en0 primary)"
            case "RX_PKT":
                state.rxPackets = UInt64(val) ?? state.rxPackets
            case "TX_PKT":
                state.txPackets = UInt64(val) ?? state.txPackets
            case "RX_B":
                state.rxBytes = UInt64(val) ?? state.rxBytes
            case "TX_B":
                state.txBytes = UInt64(val) ?? state.txBytes
            default:
                break
            }
        }
    }

    func refreshStatus() {
        if fd >= 0 {
            if let msg = readDeviceFromStart() {
                parseTelemetry(msg)
            }
        } else {
            state.powerOn = false
            state.linkUp = false
        }
        onStateChanged?(state)
    }

    func sendRawCommand(_ cmd: String) -> String {
        onLogMessage?("TX: \(cmd)")
        if fd >= 0 {
            let data = cmd + "\n"
            let written = data.withCString { write(fd, $0, strlen($0)) }
            if written < 0 {
                let err = errno
                let msg = (err == EPERM)
                    ? "ERR EPERM: EFS/NVRAM/RFS channel 245 write-protected"
                    : "ERR write failed (errno=\(err): \(String(cString: strerror(err))))"
                onLogMessage?(msg)
                return msg
            }
            if let reply = readDeviceFromStart() {
                if reply.hasPrefix("SHANNON 8890 MODEM:") {
                    parseTelemetry(reply)
                    onStateChanged?(state)
                }
                return reply
            }
            return "OK (dispatched to /dev/herolte_modem fd=\(fd))"
        } else {
            if cmd.uppercased().hasPrefix("AT+CSQ") {
                return "+CSQ: 99,99\nOK (Simulation mode — no /dev/herolte_modem)"
            } else if cmd.uppercased().hasPrefix("AT+CPIN?") {
                return "+CPIN: NOT READY\nOK (Simulation mode)"
            } else if cmd.uppercased().hasPrefix("AT+COPS?") {
                return "+COPS: 0\nOK (Simulation mode)"
            } else if cmd.uppercased().hasPrefix("AT+CREG?") {
                return "+CREG: 0,0\nOK (Simulation mode)"
            } else if cmd.uppercased().hasPrefix("AT+CGDCONT?") {
                return "+CGDCONT: none\nOK (Simulation mode)"
            }
            return "OK [Simulation mode for '\(cmd)']"
        }
    }

    func dial(number: String) {
        state.activeCall = number
        onLogMessage?("Dialing \(number)...")
        _ = sendRawCommand("ATD\(number);")
        onStateChanged?(state)
    }

    func hangup() {
        onLogMessage?("Call ended.")
        _ = sendRawCommand("ATH")
        state.activeCall = nil
        onStateChanged?(state)
    }

    func sendSMS(to number: String, body: String) {
        onLogMessage?("SMS sent to \(number): \(body)")
        _ = sendRawCommand("AT+CMGS=\"\(number)\"\n\(body)\u{1A}")
    }
}

// MARK: - Keypad / Dial Controller
final class KeypadViewController: UIViewController {
    private let displayLabel = UILabel()
    private let callButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)
    private var dialedText = ""

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "Keypad"
        setupUI()
    }

    private func setupUI() {
        displayLabel.translatesAutoresizingMaskIntoConstraints = false
        displayLabel.font = UIFont.systemFont(ofSize: 36, weight: .light)
        displayLabel.textAlignment = .center
        displayLabel.textColor = .label
        displayLabel.adjustsFontSizeToFitWidth = true
        view.addSubview(displayLabel)

        let keys = [
            ["1", "2\nABC", "3\nDEF"],
            ["4\nGHI", "5\nJKL", "6\nMNO"],
            ["7\nPQRS", "8\nTUV", "9\nWXYZ"],
            ["*", "0\n+", "#"]
        ]

        let keypadStack = UIStackView()
        keypadStack.translatesAutoresizingMaskIntoConstraints = false
        keypadStack.axis = .vertical
        keypadStack.distribution = .fillEqually
        keypadStack.spacing = 14
        view.addSubview(keypadStack)

        for row in keys {
            let rowStack = UIStackView()
            rowStack.axis = .horizontal
            rowStack.distribution = .fillEqually
            rowStack.spacing = 24
            for title in row {
                let btn = UIButton(type: .system)
                btn.titleLabel?.numberOfLines = 2
                btn.titleLabel?.textAlignment = .center
                btn.setTitle(title, for: .normal)
                btn.titleLabel?.font = UIFont.systemFont(ofSize: 22, weight: .regular)
                btn.backgroundColor = .secondarySystemFill
                btn.layer.cornerRadius = 35
                btn.clipsToBounds = true
                btn.addTarget(self, action: #selector(keyTapped(_:)), for: .touchUpInside)
                rowStack.addArrangedSubview(btn)
            }
            keypadStack.addArrangedSubview(rowStack)
        }

        callButton.translatesAutoresizingMaskIntoConstraints = false
        callButton.setTitle("Call", for: .normal)
        callButton.titleLabel?.font = UIFont.systemFont(ofSize: 20, weight: .bold)
        callButton.setTitleColor(.white, for: .normal)
        callButton.backgroundColor = .systemGreen
        callButton.layer.cornerRadius = 35
        callButton.addTarget(self, action: #selector(callTapped), for: .touchUpInside)
        view.addSubview(callButton)

        deleteButton.translatesAutoresizingMaskIntoConstraints = false
        deleteButton.setTitle("⌫", for: .normal)
        deleteButton.titleLabel?.font = UIFont.systemFont(ofSize: 24, weight: .regular)
        deleteButton.setTitleColor(.secondaryLabel, for: .normal)
        deleteButton.addTarget(self, action: #selector(deleteTapped), for: .touchUpInside)
        view.addSubview(deleteButton)

        NSLayoutConstraint.activate([
            displayLabel.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 20),
            displayLabel.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            displayLabel.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -20),
            displayLabel.heightAnchor.constraint(equalToConstant: 60),

            keypadStack.topAnchor.constraint(equalTo: displayLabel.bottomAnchor, constant: 16),
            keypadStack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            keypadStack.widthAnchor.constraint(equalToConstant: 280),
            keypadStack.heightAnchor.constraint(equalToConstant: 320),

            callButton.topAnchor.constraint(equalTo: keypadStack.bottomAnchor, constant: 20),
            callButton.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            callButton.widthAnchor.constraint(equalToConstant: 70),
            callButton.heightAnchor.constraint(equalToConstant: 70),

            deleteButton.centerYAnchor.constraint(equalTo: callButton.centerYAnchor),
            deleteButton.leadingAnchor.constraint(equalTo: callButton.trailingAnchor, constant: 30),
            deleteButton.widthAnchor.constraint(equalToConstant: 50),
            deleteButton.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    @objc private func keyTapped(_ sender: UIButton) {
        guard let text = sender.title(for: .normal) else { return }
        let char = text.components(separatedBy: "\n").first ?? ""
        dialedText += char
        displayLabel.text = dialedText
    }

    @objc private func deleteTapped() {
        guard !dialedText.isEmpty else { return }
        dialedText.removeLast()
        displayLabel.text = dialedText
    }

    @objc private func callTapped() {
        guard !dialedText.isEmpty else { return }
        ModemBridge.shared.dial(number: dialedText)
        let alert = UIAlertController(title: "Calling...", message: dialedText, preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "End Call", style: .destructive) { _ in
            ModemBridge.shared.hangup()
        })
        present(alert, animated: true)
    }
}

// MARK: - Cellular Status Controller
final class StatusViewController: UITableViewController {
    private var rows: [(String, String)] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Cellular Diagnostics"
        tableView.register(UITableViewCell.self, forCellReuseIdentifier: "cell")
        updateTable(ModemBridge.shared.state)

        ModemBridge.shared.onStateChanged = { [weak self] state in
            DispatchQueue.main.async {
                self?.updateTable(state)
            }
        }
    }

    private func updateTable(_ state: ModemState) {
        rows = [
            ("Driver Backend", state.hardwareConnected ? "/dev/herolte_modem (Live)" : "Simulation (node missing)"),
            ("Baseband Architecture", "Samsung Shannon 335 / SIPC 5.0"),
            ("SoC Modem Memory Base", "0xF0000000 (136 MiB)"),
            ("IPC Shared Memory (SBD)", state.sbdInfo),
            ("Mailbox MMIO", "0x10540000 (ISSR0=\(state.issr0Hex), ISSR1=\(state.issr1Hex))"),
            ("PMU CP Power Status", state.powerOn ? "Powered ON (\(state.cpCtrlHex), STAT=\(state.cpStatHex))" : "Powered OFF (\(state.cpCtrlHex), STAT=\(state.cpStatHex))"),
            ("SIM / Baseband State", state.simState),
            ("Network Operator", state.operatorName),
            ("Radio Access Tech (RAT)", state.rat),
            ("PDP Virtual Interface", state.linkUp ? "en1 (Link UP)" : "en1 (Link DOWN, Wi-Fi en0 primary)"),
            ("Cellular IP / Link", state.ipAddress),
            ("Network Rx Traffic", "\(state.rxPackets) pkts (\(state.rxBytes / 1024) KiB)"),
            ("Network Tx Traffic", "\(state.txPackets) pkts (\(state.txBytes / 1024) KiB)"),
            ("Active Voice Session", state.activeCall ?? "None (Idle)"),
            ("Hardware Protection", "EFS (sda3) / S-Boot / CH245 LOCKED")
        ]
        tableView.reloadData()
    }

    override func tableView(_ tv: UITableView, numberOfRowsInSection s: Int) -> Int {
        rows.count
    }

    override func tableView(_ tv: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let cell = tv.dequeueReusableCell(withIdentifier: "cell", for: ip)
        var cfg = UIListContentConfiguration.valueCell()
        let r = rows[ip.row]
        cfg.text = r.0
        cfg.secondaryText = r.1
        cfg.textProperties.font = UIFont.systemFont(ofSize: 14, weight: .medium)
        cfg.secondaryTextProperties.font = UIFont.monospacedSystemFont(ofSize: 13, weight: .regular)
        cell.contentConfiguration = cfg
        return cell
    }
}

// MARK: - SMS & Terminal Controller
final class SMSViewController: UIViewController {
    private let recipientField = UITextField()
    private let messageField = UITextField()
    private let logTextView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        title = "SMS & Terminal"
        setupUI()

        ModemBridge.shared.onLogMessage = { [weak self] msg in
            DispatchQueue.main.async {
                self?.appendLog(msg)
            }
        }
    }

    private func setupUI() {
        recipientField.translatesAutoresizingMaskIntoConstraints = false
        recipientField.placeholder = "Phone Number / AT Command"
        recipientField.borderStyle = .roundedRect
        recipientField.autocapitalizationType = .none
        recipientField.autocorrectionType = .no
        recipientField.font = UIFont.monospacedSystemFont(ofSize: 14, weight: .regular)
        view.addSubview(recipientField)

        messageField.translatesAutoresizingMaskIntoConstraints = false
        messageField.placeholder = "Message text (empty for AT query)"
        messageField.borderStyle = .roundedRect
        view.addSubview(messageField)

        let sendButton = UIButton(type: .system)
        sendButton.translatesAutoresizingMaskIntoConstraints = false
        sendButton.setTitle("Send / Exec", for: .normal)
        sendButton.titleLabel?.font = UIFont.systemFont(ofSize: 16, weight: .bold)
        sendButton.backgroundColor = .systemBlue
        sendButton.setTitleColor(.white, for: .normal)
        sendButton.layer.cornerRadius = 8
        sendButton.addTarget(self, action: #selector(sendTapped), for: .touchUpInside)
        view.addSubview(sendButton)

        let quickStack = UIStackView()
        quickStack.translatesAutoresizingMaskIntoConstraints = false
        quickStack.axis = .horizontal
        quickStack.distribution = .fillEqually
        quickStack.spacing = 8
        for cmd in ["STATUS", "PMU", "MBOX", "AT+CSQ"] {
            let b = UIButton(type: .system)
            b.setTitle(cmd, for: .normal)
            b.titleLabel?.font = UIFont.monospacedSystemFont(ofSize: 12, weight: .semibold)
            b.backgroundColor = .secondarySystemFill
            b.layer.cornerRadius = 6
            b.addTarget(self, action: #selector(quickCommandTapped(_:)), for: .touchUpInside)
            quickStack.addArrangedSubview(b)
        }
        view.addSubview(quickStack)

        logTextView.translatesAutoresizingMaskIntoConstraints = false
        logTextView.isEditable = false
        logTextView.backgroundColor = .secondarySystemBackground
        logTextView.font = UIFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        logTextView.layer.cornerRadius = 8
        view.addSubview(logTextView)

        NSLayoutConstraint.activate([
            recipientField.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 12),
            recipientField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            recipientField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            recipientField.heightAnchor.constraint(equalToConstant: 40),

            messageField.topAnchor.constraint(equalTo: recipientField.bottomAnchor, constant: 10),
            messageField.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            messageField.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            messageField.heightAnchor.constraint(equalToConstant: 40),

            sendButton.topAnchor.constraint(equalTo: messageField.bottomAnchor, constant: 10),
            sendButton.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            sendButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            sendButton.heightAnchor.constraint(equalToConstant: 44),

            quickStack.topAnchor.constraint(equalTo: sendButton.bottomAnchor, constant: 10),
            quickStack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            quickStack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            quickStack.heightAnchor.constraint(equalToConstant: 34),

            logTextView.topAnchor.constraint(equalTo: quickStack.bottomAnchor, constant: 10),
            logTextView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            logTextView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            logTextView.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
        ])

        appendLog("HeroPhone Modem Terminal initialized.")
        appendLog("Hardware commands: STATUS, PMU, MBOX, AT+CSQ, AT+CPIN?, AT+COPS?")
    }

    @objc private func quickCommandTapped(_ sender: UIButton) {
        guard let cmd = sender.title(for: .normal) else { return }
        let resp = ModemBridge.shared.sendRawCommand(cmd)
        appendLog(resp)
    }

    private func appendLog(_ msg: String) {
        let timestamp = DateFormatter.localizedString(from: Date(), dateStyle: .none, timeStyle: .medium)
        logTextView.text = (logTextView.text ?? "") + "[\(timestamp)] \(msg)\n"
        let bottom = NSRange(location: (logTextView.text as NSString).length, length: 0)
        logTextView.scrollRangeToVisible(bottom)
    }

    @objc private func sendTapped() {
        guard let target = recipientField.text?.trimmingCharacters(in: .whitespaces), !target.isEmpty else { return }
        let body = messageField.text?.trimmingCharacters(in: .whitespaces) ?? ""
        let upper = target.uppercased()

        if upper.hasPrefix("AT") || upper == "STATUS" || upper == "PMU" || upper == "MBOX" || body.isEmpty {
            let resp = ModemBridge.shared.sendRawCommand(target)
            appendLog(resp)
        } else {
            ModemBridge.shared.sendSMS(to: target, body: body)
            appendLog("Sent SMS to \(target): \(body)")
        }
        messageField.text = ""
    }
}

// MARK: - App Delegate & Scene Root
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ app: UIApplication,
                     didFinishLaunchingWithOptions opts: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let w = UIWindow(frame: UIScreen.main.bounds)
        let tab = UITabBarController()

        let keypadNav = UINavigationController(rootViewController: KeypadViewController())
        keypadNav.tabBarItem = UITabBarItem(title: "Keypad", image: nil, tag: 0)

        let statusNav = UINavigationController(rootViewController: StatusViewController(style: .insetGrouped))
        statusNav.tabBarItem = UITabBarItem(title: "Diagnostics", image: nil, tag: 1)

        let smsNav = UINavigationController(rootViewController: SMSViewController())
        smsNav.tabBarItem = UITabBarItem(title: "SMS/Terminal", image: nil, tag: 2)

        tab.viewControllers = [keypadNav, statusNav, smsNav]
        w.rootViewController = tab
        w.makeKeyAndVisible()
        window = w
        return true
    }
}

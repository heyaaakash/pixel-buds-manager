import Cocoa

@main
enum Main {
    @MainActor
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--test") {
            exit(ProtocolTests.runAll() ? 0 : 1)
        }
        if args.contains("--diag") {
            exit(runLiveDiagnostics())
        }

        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }

    @MainActor
    static func runLiveDiagnostics() -> Int32 {
        let client = MaestroClient()
        var connected: Bool?
        var readNoiseControl = false

        client.onLog = { print($0) }
        client.connect { result in
            switch result {
            case .failure(let error):
                print(error.localizedDescription)
                connected = false
            case .success:
                connected = true
                client.readSetting(.currentAncrState) { result in
                    readNoiseControl = true
                    if case .success(let value) = result,
                       let raw = value.asInt32, let mode = AncState(rawValue: raw) {
                        print("Noise control: \(mode.title)")
                    } else {
                        print("Noise control unavailable.")
                    }
                }
            }
        }

        let deadline = Date().addingTimeInterval(24)
        while connected != false, !readNoiseControl, Date() < deadline {
            RunLoop.current.run(until: Date().addingTimeInterval(0.1))
        }

        let succeeded = connected == true && readNoiseControl
        if connected == nil { print("Bluetooth diagnostics timed out.") }
        client.disconnect()
        return succeeded ? 0 : 1
    }
}

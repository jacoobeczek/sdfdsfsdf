import SwiftUI
import AVFoundation
import Network

struct ContentView: View {
    @AppStorage("history") private var historyData = Data()
    @AppStorage("multi") private var multi = false
    @AppStorage("host") private var host = ""
    @AppStorage("pin") private var pin = ""
    @State private var history: [ScanItem] = []
    @State private var showHistory = false
    @State private var showSettings = false
    @State private var resending = false
    @State private var askQty = false
    @State private var pending = ""
    @State private var qty = 2
    @State private var status = "Nakieruj kamerę na kod"
    @State private var failed = false
    @State private var torch = false
    @State private var cameraDenied = false
    @State private var lastCode = ""
    @State private var lastSeen = Date.distantPast
    @State private var player: AVAudioPlayer?
    @Environment(\.openURL) private var openURL

    private var unsent: Int { history.filter { !$0.sent }.count }

    var body: some View {
        ZStack {
            Scanner(torch: torch, onCode: handle, onDenied: { cameraDenied = true })
                .ignoresSafeArea()
            VStack {
                statusBar
                Spacer()
                if cameraDenied {
                    Button("Włącz kamerę w Ustawieniach") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.borderedProminent)
                    Spacer()
                }
                controls
            }
            .padding()
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        }
        .preferredColorScheme(.dark)
        .tint(.yellow)
        .sheet(isPresented: $askQty) {
            QuantityView(code: pending, quantity: $qty, onSend: sendMany) {
                askQty = false
                status = "Anulowano"
            }
        }
        .sheet(isPresented: $showSettings) { SettingsView() }
        .sheet(isPresented: $showHistory) {
            HistoryView(history: history, status: status, busy: resending, onSend: resend) {
                history.removeAll { $0.sent }
                save()
            }
        }
        .onAppear(perform: start)
    }

    private var statusBar: some View {
        HStack(spacing: 12) {
            Image(systemName: failed ? "exclamationmark.triangle.fill" : "barcode.viewfinder")
                .foregroundStyle(failed ? .red : .yellow)
                .accessibilityHidden(true)
            Text(status)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button { showSettings = true } label: {
                Label("Ustawienia", systemImage: "gearshape.fill")
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .glassBackground()
    }

    private var controls: some View {
        HStack(spacing: 12) {
            ControlButton(title: multi ? "Wiele: tak" : "Wiele: nie",
                          symbol: "square.stack.3d.up.fill", active: multi) { multi.toggle() }
            ControlButton(title: "Latarka",
                          symbol: torch ? "flashlight.on.fill" : "flashlight.off.fill",
                          active: torch) { torch.toggle() }
            ControlButton(title: unsent == 0 ? "Historia" : "Czeka: \(unsent)",
                          symbol: "list.bullet", active: unsent > 0) { showHistory = true }
        }
    }

    private func start() {
        history = (try? JSONDecoder().decode([ScanItem].self, from: historyData)) ?? []
        UIApplication.shared.isIdleTimerDisabled = true
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        if let url = Bundle.main.url(forResource: "beep", withExtension: "mp3") {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
        }
        if host.isEmpty { showSettings = true }
    }

    // Ten sam kod jest wysyłany ponownie dopiero po zniknięciu z kadru na 1,5 s
    func handle(_ code: String) {
        if showSettings || showHistory || askQty || resending {
            // kod nadal w kadrze: nie pytaj o niego od razu po zamknięciu okna
            if code == lastCode { lastSeen = Date() }
            return
        }
        let now = Date()
        let repeated = code == lastCode && now.timeIntervalSince(lastSeen) < 1.5
        lastCode = code
        lastSeen = now
        if repeated { return }
        player?.currentTime = 0
        player?.play()
        if multi {
            pending = code
            qty = 2
            askQty = true
            return
        }
        let item = ScanItem(code: code)
        history.insert(item, at: 0)
        // Limit 500 wpisów: najpierw usuwane są najstarsze wysłane
        if history.count > 500 {
            history.remove(at: history.lastIndex { $0.sent } ?? history.count - 1)
        }
        save()
        send(item)
    }

    func sendMany() {
        askQty = false
        let items = (0..<qty).map { _ in ScanItem(code: pending) }
        history.insert(contentsOf: items, at: 0)
        // usuwane są tylko najstarsze wysłane, niewysłane zostają
        while history.count > 500, let i = history.lastIndex(where: { $0.sent }) { history.remove(at: i) }
        save()
        resend(items)
    }

    func save() {
        historyData = (try? JSONEncoder().encode(history)) ?? Data()
    }

    // Po kolei; przerywa przy pierwszym błędzie
    func resend(_ items: [ScanItem]) {
        guard let first = items.first else { resending = false; return }
        resending = true
        send(first) { ok in
            if ok {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { resend(Array(items.dropFirst())) }
            } else {
                resending = false
            }
        }
    }

    func send(_ item: ScanItem, then: @escaping (Bool) -> Void = { _ in }) {
        let code = item.code
        failed = false
        status = "Wysyłam \(code)…"
        let conn = NWConnection(host: NWEndpoint.Host(host.trimmingCharacters(in: .whitespaces)),
                                port: 8765, using: .tcp)
        var done = false
        func finish(_ text: String, ok: Bool = false) {
            if done { return }
            done = true
            if ok, let i = history.firstIndex(where: { $0.id == item.id }) {
                history[i].sent = true
                save()
            }
            defer { then(ok) }
            failed = !ok
            UINotificationFeedbackGenerator().notificationOccurred(ok ? .success : .error)
            status = text
            conn.cancel()
        }
        conn.stateUpdateHandler = { state in
            switch state {
            case .ready:
                conn.send(content: Data("\(pin)\t\(code)\n".utf8), completion: .contentProcessed { _ in })
                conn.receive(minimumIncompleteLength: 2, maximumLength: 16) { data, _, _, _ in
                    let ok = data.map { String(decoding: $0, as: UTF8.self) } == "OK"
                    finish(ok ? "Wysłano: \(code)" : "BŁĄD: sprawdź PIN (\(code))", ok: ok)
                }
            case .failed:
                finish("BŁĄD połączenia, NIE wysłano: \(code)")
            default: break
            }
        }
        conn.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            finish("Brak odpowiedzi z PC, sprawdź kod: \(code)")
        }
    }
}

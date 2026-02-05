import SwiftUI
import Network
import Combine
import UserNotifications

final class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()

    @Published private(set) var isDisconnected: Bool = false

    private let _m = NWPathMonitor()
    private let _q = DispatchQueue(label: "NetworkMonitorQueue")

    private init() {
        _m.pathUpdateHandler = { [weak self] path in
            DispatchQueue.main.async {
                self?.isDisconnected = (path.status != .satisfied)
            }
        }
        _m.start(queue: _q)
    }
}

extension View {
    func outlineText(color: Color, width: CGFloat) -> some View {
        modifier(StrokeModifier(strokeSize: width, strokeColor: color))
    }
}

struct StrokeModifier: ViewModifier {
    private let id = UUID()
    var strokeSize: CGFloat = 1
    var strokeColor: Color = .blue

    func body(content: Content) -> some View {
        content
            .padding(strokeSize * 2)
            .background(
                Rectangle()
                    .foregroundStyle(strokeColor)
                    .mask { outline(context: content) }
            )
    }

    func outline(context: Content) -> some View {
        Canvas { ctx, size in
            ctx.addFilter(.alphaThreshold(min: 0.01))
            ctx.drawLayer { layer in
                if let sym = ctx.resolveSymbol(id: id) {
                    layer.draw(sym, at: .init(x: size.width / 2, y: size.height / 2))
                }
            }
        } symbols: {
            context.tag(id)
                .blur(radius: strokeSize)
        }
    }
}
struct URLModel: Identifiable, Equatable {
    let id = UUID()
    let urlString: String
}


struct LoadingView: View {
    @Environment(\.scenePhase) private var _scenePhase

    @Environment(\.verticalSizeClass) private var _v
    @Environment(\.horizontalSizeClass) private var _h

    @State private var _hasHandledConv = false

    @State private var _pushSheet = false
    @State private var _mainSheet = false
    @State private var _noNetSheet = false

    @State private var _cfgItem: URLModel? = nil
    @State private var _notifUrl: String? = nil

    @StateObject private var _net = NetworkMonitor.shared

    private let lastDeniedKey = "lastNotificationDeniedDate"
    private let configExpiresKey = "config_expires"
    private let configUrlKey = "config_url"
    private let configNoMoreRequestsKey = "config_no_more_requests"

    private var isPortrait: Bool { _v == .regular && _h == .compact }
    private var isLandscape: Bool { _v == .compact && _h == .regular }

    var body: some View {
        rootView
            .onReceive(_net.$isDisconnected) { bad in
                if bad { _noNetSheet = true }
            }

            
            .fullScreenCover(item: $_cfgItem) { item in
                Abstain(urlString: item.urlString)
                    .onReceive(NotificationCenter.default.publisher(for: .openUrlFromNotification)) { note in
                        _notifUrl = (note.userInfo?["url"] as? String) ?? _notifUrl
                    }
                    .fullScreenCover(isPresented: Binding(
                        get: { _notifUrl != nil },
                        set: { v in if !v { _notifUrl = nil } }
                    )) {
                        if let u = _notifUrl {
                            Abstain(urlString: u).ignoresSafeArea()
                        }
                    }
                    .ignoresSafeArea(.keyboard)
                    .ignoresSafeArea()
            }

            .onReceive(NotificationCenter.default.publisher(for: .openUrlFromNotification)) { note in
                _notifUrl = (note.userInfo?["url"] as? String) ?? _notifUrl
            }
            .fullScreenCover(isPresented: Binding(
                get: { _notifUrl != nil },
                set: { v in if !v { _notifUrl = nil } }
            )) {
                if let u = _notifUrl {
                    Abstain(urlString: u).ignoresSafeArea()
                }
            }

            .onReceive(NotificationCenter.default.publisher(for: .datraRecieved)) { _ in
                DispatchQueue.main.async {
                    guard !_noNetSheet else { return }
                    guard !_hasHandledConv else {
                        print("Conversion event ignored due to recent handling")
                        return
                    }

                    let organic = UserDefaults.standard.bool(forKey: "is_organic_conversion")
                    if organic {
                        _mainSheet = true
                    } else {
                        _checkNotificationsThenProceed()
                    }
                    _hasHandledConv = true
                }
            }

            .onReceive(NotificationCenter.default.publisher(for: .notificationPermissionResult)) { _ in
                _requestConfig()
            }

            .fullScreenCover(isPresented: $_pushSheet) { NotificationView() }
            .fullScreenCover(isPresented: $_mainSheet) {
                RootTabView()
                    .environmentObject(ChallengesViewModel())
            }
            .fullScreenCover(isPresented: $_noNetSheet) { NoInternet() }
    }

    @ViewBuilder
    private var rootView: some View {
        VStack {
            if isPortrait {
                ZStack {
                    Image("loadport")
                        .resizable()
                        .ignoresSafeArea()

                    VStack(spacing: 150) {
                        Spacer()
                        VStack(spacing: 30) {
                            Spacer()
                            ProgressView()
                                .scaleEffect(3.0)
                                .padding(.top)
                                .tint(.white)
                            Spacer()
                        }
                    }
                    .padding(.vertical, 20)
                }
            } else {
                ZStack {
                    Image("loadland")
                        .resizable()
                        .ignoresSafeArea()

                    VStack(spacing: 10) {
                        Spacer()
                        ProgressView()
                            .scaleEffect(3.0)
                            .tint(.white)
                    }
                    .padding(.bottom, 80)
                }
            }
        }
    }
}


extension LoadingView {

    private func _checkNotificationsThenProceed() {
        UNUserNotificationCenter.current().getNotificationSettings { s in
            switch s.authorizationStatus {
            case .notDetermined:
                if _canAskAgain() {
                    _pushSheet = true
                } else {
                    _requestConfig()
                }
            case .denied:
                _requestConfig()
            case .authorized, .provisional, .ephemeral:
                _requestConfig()
            @unknown default:
                _requestConfig()
            }
        }
    }

    private func _canAskAgain() -> Bool {
        if let lastDenied = UserDefaults.standard.object(forKey: lastDeniedKey) as? Date {
            let threeDaysAgo = Calendar.current.date(byAdding: .day, value: -3, to: Date())!
            return lastDenied < threeDaysAgo
        }
        return true
    }

    private func _requestConfig() {
        if UserDefaults.standard.bool(forKey: configNoMoreRequestsKey) {
            print("Config requests are disabled by flag, exiting sendConfigRequest")
            DispatchQueue.main.async { _finishWithoutConfig() }
            return
        }

        guard let raw = UserDefaults.standard.data(forKey: "conversion_data") else {
            print("Conversion data not found in UserDefaults")
            DispatchQueue.main.async {
                UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                _finishWithoutConfig()
            }
            return
        }

        guard var payload = (try? JSONSerialization.jsonObject(with: raw, options: [])) as? [String: Any] else {
            print("Failed to deserialize conversion data")
            DispatchQueue.main.async {
                UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                _finishWithoutConfig()
            }
            return
        }

        payload["push_token"] = UserDefaults.standard.string(forKey: "fcmToken") ?? ""
        payload["af_id"] = UserDefaults.standard.string(forKey: "apps_flyer_id") ?? ""
        payload["bundle_id"] = "com.app.stillabstain"
        payload["os"] = "iOS"
        payload["store_id"] = "6758387851"
        payload["locale"] = Locale.current.identifier
        payload["firebase_project_id"] = "262324241467"

        do {
            let body = try JSONSerialization.data(withJSONObject: payload, options: [])
            let endpoint = URL(string: "https://stillabstain.com/config.php")!

            var r = URLRequest(url: endpoint)
            r.httpMethod = "POST"
            r.setValue("application/json", forHTTPHeaderField: "Content-Type")
            r.httpBody = body

            URLSession.shared.dataTask(with: r) { data, response, error in
                if let error = error {
                    print("Request error: \(error)")
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                        _finishWithoutConfig()
                    }
                    return
                }

                guard let http = response as? HTTPURLResponse else {
                    print("Invalid response")
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                        _finishWithoutConfig()
                    }
                    return
                }

                guard (200...299).contains(http.statusCode) else {
                    print("Server returned status code \(http.statusCode)")
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                        _finishWithoutConfig()
                    }
                    return
                }

                guard let data else { return }

                do {
                    if let json = try JSONSerialization.jsonObject(with: data, options: []) as? [String: Any] {
                        print("Config response JSON: \(json)")
                        DispatchQueue.main.async { _handleConfig(json) }
                    }
                } catch {
                    print("Failed to parse response JSON: \(error)")
                    DispatchQueue.main.async {
                        UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                        _finishWithoutConfig()
                    }
                }
            }.resume()

        } catch {
            print("Failed to serialize request body: \(error)")
            DispatchQueue.main.async {
                UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
                _finishWithoutConfig()
            }
        }
    }

    private func _handleConfig(_ json: [String: Any]) {
        if let ok = json["ok"] as? Bool, ok,
           let u = json["url"] as? String,
           let exp = json["expires"] as? TimeInterval {

            UserDefaults.standard.set(u, forKey: configUrlKey)
            UserDefaults.standard.set(exp, forKey: configExpiresKey)
            UserDefaults.standard.removeObject(forKey: configNoMoreRequestsKey)
            UserDefaults.standard.synchronize()

            guard _notifUrl == nil else { return }

            _cfgItem = URLModel(urlString: u)
            print("Config saved: url = \(u), expires = \(exp)")
        } else {
            UserDefaults.standard.set(true, forKey: configNoMoreRequestsKey)
            UserDefaults.standard.synchronize()
            print("No valid config or error received, further requests disabled")
            _finishWithoutConfig()
        }
    }

    private func _finishWithoutConfig() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
            _mainSheet = true
        }
    }
}

#Preview {
    LoadingView()
}

import SwiftUI
import WebKit

// MARK: - 网页壳入口
// iOS 端统一改为「壳 + 云端网页」架构，与 Android / 桌面端一致：
//   · 航班工具、聊天、账号、管理员入口全部来自同一个云端页面，永不再落后于网页
//   · 彻底移除旧原生端的实名认证（线上已删除该接口，旧版会卡死新用户）
//   · 保留服务器切换能力（JS 桥 switchServer / getServer，与 Android 一致）
struct RootView: View {
    @State private var serverURL: String = Self.buildURL()
    @State private var showServerInput = false
    @State private var serverInput: String = ""
    @State private var reloadToken = UUID()

    var body: some View {
        ZStack {
            WebViewHost(url: serverURL, token: reloadToken, onRequestSwitch: {
                serverInput = Config.server
                showServerInput = true
            })
            .edgesIgnoringSafeArea(.all)
        }
        .alert("切换服务器", isPresented: $showServerInput) {
            TextField("云端或局域网地址", text: $serverInput)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            Button("取消", role: .cancel) {}
            Button("连接") {
                let u = Self.normalize(serverInput)
                guard !u.isEmpty else { return }
                Config.server = u
                serverURL = Self.buildURL()
                reloadToken = UUID()
            }
        } message: {
            Text("所有设备连同一个服务器即可互通。云端=公网共用；局域网=同一 WiFi 下自建服务器。")
        }
    }

    private static func buildURL() -> String {
        var base = Config.server.trimmingCharacters(in: .whitespacesAndNewlines)
        if base.isEmpty { base = Config.defaultServer }
        while base.hasSuffix("/") { base = String(base.dropLast()) }
        return base + "/?sharecode=" + Config.shareCode
    }

    private static func normalize(_ input: String) -> String {
        var u = input.trimmingCharacters(in: .whitespacesAndNewlines)
        if u.isEmpty { return "" }
        if !u.lowercased().hasPrefix("http://") && !u.lowercased().hasPrefix("https://") {
            u = "http://" + u
        }
        return u
    }
}

// MARK: - WKWebView 壳
struct WebViewHost: UIViewRepresentable {
    let url: String
    let token: UUID
    let onRequestSwitch: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onRequestSwitch: onRequestSwitch) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []

        // JS 桥：网页设置页可调用 window.WebKitBridge.switchServer(url) 切换服务器
        let serverLiteral = "\"" + Config.server.replacingOccurrences(of: "\"", with: "\\\"") + "\""
        let bridge = WKUserScript(source: """
        window.WebKitBridge = {
          switchServer: function(u){ window.webkit.messageHandlers.switchServer.postMessage(String(u||'')); },
          getServer: function(){ return \(serverLiteral); }
        };
        """, injectionTime: .atDocumentStart, forMainFrameOnly: false)
        config.userContentController.addUserScript(bridge)
        config.userContentController.add(context.coordinator, name: "switchServer")

        let wv = WKWebView(frame: .zero, configuration: config)
        wv.navigationDelegate = context.coordinator
        wv.scrollView.bounces = false
        wv.backgroundColor = UIColor(hex: "#eaf3ff")

        if let u = URL(string: url) {
            wv.load(URLRequest(url: u))
        }
        context.coordinator.loadedURL = url
        context.coordinator.loadedToken = token
        return wv
    }

    func updateUIView(_ wv: WKWebView, context: Context) {
        if context.coordinator.loadedURL != url || context.coordinator.loadedToken != token {
            context.coordinator.loadedURL = url
            context.coordinator.loadedToken = token
            if let u = URL(string: url) { wv.load(URLRequest(url: u)) }
        }
    }

    static func dismantleUIView(_ wv: WKWebView, coordinator: Coordinator) {
        wv.configuration.userContentController.removeScriptMessageHandler(forName: "switchServer")
    }

    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var loadedURL: String = ""
        var loadedToken: UUID?
        let onRequestSwitch: () -> Void
        init(onRequestSwitch: @escaping () -> Void) { self.onRequestSwitch = onRequestSwitch }

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "switchServer" {
                if let u = message.body as? String, !u.isEmpty {
                    var normalized = u.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !normalized.lowercased().hasPrefix("http://") && !normalized.lowercased().hasPrefix("https://") {
                        normalized = "http://" + normalized
                    }
                    Config.server = normalized
                }
                DispatchQueue.main.async { self.onRequestSwitch() }
            }
        }
    }
}

// MARK: - 启动页（保留，供兼容；网页壳下不再显示）
struct LaunchView: View {
    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#cfe7ff"), Color(hex: "#eaf4ff"), Color(hex: "#f7fbff")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 46))
                    .foregroundColor(.white)
                    .frame(width: 84, height: 84)
                    .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
                    .cornerRadius(24)
                    .shadow(color: Color(hex: "#2f7dff").opacity(0.4), radius: 16, y: 8)
                Text("Chatplane").font(.title2.bold()).foregroundColor(Color(hex: "#15294a"))
                ProgressView().tint(Color(hex: "#2f7dff"))
            }
        }
    }
}

// MARK: - 颜色 / UIColor 工具
extension Color {
    init(hex: String) {
        let h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        let r = Double((v >> 16) & 0xFF) / 255
        let g = Double((v >> 8) & 0xFF) / 255
        let b = Double(v & 0xFF) / 255
        self.init(red: r, green: g, blue: b)
    }
}

extension UIColor {
    convenience init(hex: String) {
        let h = hex.trimmingCharacters(in: .alphanumerics.inverted)
        var v: UInt64 = 0
        Scanner(string: h).scanHexInt64(&v)
        self.init(red: CGFloat((v >> 16) & 0xFF) / 255,
                  green: CGFloat((v >> 8) & 0xFF) / 255,
                  blue: CGFloat(v & 0xFF) / 255,
                  alpha: 1)
    }
}

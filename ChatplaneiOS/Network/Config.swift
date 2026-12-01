import Foundation

enum Config {
    // 服务端地址（与 Android strings.xml / Web README 一致）
    static let defaultServer = "https://chatplane-connect.app.workbuddy.host"
    static let defaultShareCode = "RQS5ZO3NO2"

    // 用户可在「设置」里覆盖，存 UserDefaults
    private enum Key {
        static let server = "cp_server"
        static let share = "cp_share"
        static let token = "cp_token"
    }

    static var server: String {
        get {
            let v = UserDefaults.standard.string(forKey: Key.server) ?? ""
            return v.isEmpty ? defaultServer : v
        }
        set { UserDefaults.standard.set(newValue, forKey: Key.server) }
    }
    static var shareCode: String {
        get { UserDefaults.standard.string(forKey: Key.share) ?? defaultShareCode }
        set { UserDefaults.standard.set(newValue, forKey: Key.share) }
    }
    static var token: String {
        get { UserDefaults.standard.string(forKey: Key.token) ?? "" }
        set {
            if newValue.isEmpty { UserDefaults.standard.removeObject(forKey: Key.token) }
            else { UserDefaults.standard.set(newValue, forKey: Key.token) }
        }
    }

    static func apiURL(_ path: String, query: [String: String] = [:]) -> URL {
        var c = URLComponents(string: server + path)!
        var items = [URLQueryItem(name: "sharecode", value: shareCode)]
        if !token.isEmpty { items.append(URLQueryItem(name: "token", value: token)) }
        query.forEach { items.append(URLQueryItem(name: $0.key, value: $0.value)) }
        c.queryItems = items
        return c.url!
    }

    static func wsURL() -> URL {
        var base = server
        if base.hasPrefix("https://") { base = "wss://" + base.dropFirst(8) }
        else if base.hasPrefix("http://") { base = "ws://" + base.dropFirst(7) }
        var c = URLComponents(string: base + "/socket.io/")!
        c.queryItems = [
            URLQueryItem(name: "EIO", value: "4"),
            URLQueryItem(name: "transport", value: "websocket"),
            URLQueryItem(name: "sharecode", value: shareCode)
        ]
        return c.url!
    }
}

enum APIError: LocalizedError, Equatable {
    case message(String)
    case invalidResponse
    var errorDescription: String? {
        switch self {
        case .message(let s): return s
        case .invalidResponse: return "服务返回异常"
        }
    }
}

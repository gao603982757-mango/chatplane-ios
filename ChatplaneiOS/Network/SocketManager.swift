import Foundation
import os

/// 自实现的 Socket.IO v4 / Engine.IO v4 WebSocket 客户端（零第三方依赖）。
/// 支持：握手鉴权、心跳、服务端/客户端事件、ack 回调、断线自动重连。
final class SocketManager {
    static let shared = SocketManager()

    // 回调（均在主线程执行）
    var onEvent: ((_ name: String, _ args: [Any]) -> Void)?
    var onStatus: ((_ connected: Bool) -> Void)?

    private var task: URLSessionWebSocketTask?
    private var session: URLSession!
    private let lock = NSLock()
    private var ackCounter = 0
    private var ackHandlers: [Int: ([Any]) -> Void] = [:]
    private var shouldReconnect = false
    private var reconnectWork: DispatchWorkItem?
    private var connected = false
    private let log = OSLog(subsystem: "com.chatplane.ios", category: "socket")

    init() {
        session = URLSession(configuration: .default)
    }

    // MARK: - 连接控制

    func connect() {
        shouldReconnect = true
        reconnectWork?.cancel()
        open()
    }

    func stop() {
        shouldReconnect = false
        reconnectWork?.cancel()
        lock.lock()
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        ackHandlers.removeAll()
        lock.unlock()
        setConnected(false)
    }

    private func open() {
        guard shouldReconnect else { return }
        let url = Config.wsURL()
        let t = session.webSocketTask(with: url)
        lock.lock()
        task = t
        lock.unlock()
        t.resume()
        os_log("WS 连接 %{public}@", log: log, type: .info, url.absoluteString)
        receiveLoop(on: t)
    }

    private func scheduleReconnect() {
        guard shouldReconnect else { return }
        reconnectWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self = self, self.shouldReconnect else { return }
            os_log("WS 2 秒后重连…", log: log)
            self.open()
        }
        reconnectWork = work
        DispatchQueue.global().asyncAfter(deadline: .now() + 2, execute: work)
    }

    // MARK: - 接收循环

    private func receiveLoop(on t: URLSessionWebSocketTask) {
        t.receive { [weak self] result in
            guard let self = self else { return }
            switch result {
            case .success(let message):
                switch message {
                case .string(let s): self.handleRaw(s)
                case .data(let d):
                    if let s = String(data: d, encoding: .utf8) { self.handleRaw(s) }
                @unknown default: break
                }
                self.receiveLoop(on: t)
            case .failure(let err):
                os_log("WS 断开: %{public}@", log: log, type: .error, err.localizedDescription)
                self.setConnected(false)
                self.scheduleReconnect()
            }
        }
    }

    /// 解析 Engine.IO v4 帧
    private func handleRaw(_ raw: String) {
        guard let first = raw.first else { return }
        if first == "0" {
            // OPEN：发送 Socket.IO CONNECT，携带 token 鉴权
            var auth: [String: Any] = [:]
            if !Config.token.isEmpty { auth["token"] = Config.token }
            let authJSON = (try? JSONSerialization.data(withJSONObject: auth)) ?? Data("{}".utf8)
            let authStr = String(data: authJSON, encoding: .utf8) ?? "{}"
            sendRaw("40" + authStr)
            return
        }
        if raw == "2" { sendRaw("3"); return }   // PING -> PONG
        if raw == "3" { return }                 // PONG
        if first == "4" {
            handleSocketIO(String(raw.dropFirst()))
        }
    }

    /// 解析 Socket.IO 包：0=CONNECT, 2=EVENT, 3=ACK, 4=CONNECT_ERROR
    private func handleSocketIO(_ body: String) {
        guard let type = body.first else { return }
        let rest = String(body.dropFirst())

        if type == "0" {
            setConnected(true)
            return
        }
        if type == "4" {
            setConnected(false)
            return
        }
        if type == "1" {
            setConnected(false)
            return
        }

        if type == "2" || type == "3" {
            // 可选 ack id：跟在类型字符后的数字
            var idx = rest.startIndex
            var ackID: Int?
            while idx < rest.endIndex, rest[idx].isNumber {
                if ackID == nil { ackID = Int(String(rest[idx])) }
                else { ackID = ackID! * 10 + Int(String(rest[idx]))! }
                idx = rest.index(after: idx)
            }
            let jsonPart = String(rest[idx...])
            guard let data = jsonPart.data(using: .utf8),
                  let arr = (try? JSONSerialization.jsonObject(with: data)) as? [Any] else { return }

            if type == "3", let aid = ackID {
                var handler: (([Any]) -> Void)?
                lock.lock(); handler = ackHandlers.removeValue(forKey: aid); lock.unlock()
                handler?(arr)
                return
            }
            if type == "2" {
                guard let name = arr.first as? String else { return }
                let args = Array(arr.dropFirst())
                DispatchQueue.main.async { [weak self] in self?.onEvent?(name, args) }
            }
        }
    }

    // MARK: - 发送

    func emit(_ event: String, _ args: [Any] = [], ack: (([Any]) -> Void)? = nil) {
        var arr: [Any] = [event] + args
        var packet = "42"
        if let ack = ack {
            lock.lock()
            ackCounter += 1
            let id = ackCounter
            ackHandlers[id] = ack
            lock.unlock()
            packet += String(id)
        }
        guard let data = try? JSONSerialization.data(withJSONObject: arr, options: []),
              let json = String(data: data, encoding: .utf8) else { return }
        sendRaw(packet + json)
    }

    private func sendRaw(_ text: String) {
        lock.lock()
        let t = task
        lock.unlock()
        t?.send(.string(text)) { [weak self] err in
            if let err = err {
                os_log("WS 发送失败: %{public}@", log: self?.log ?? .default, type: .error, err.localizedDescription)
            }
        }
    }

    private func setConnected(_ value: Bool) {
        let changed = lock.synchronized { () -> Bool in
            let c = self.connected
            self.connected = value
            return c != value
        }
        if changed {
            DispatchQueue.main.async { [weak self] in self?.onStatus?(value) }
        }
    }
}

private extension NSLock {
    func synchronized<T>(_ body: () -> T) -> T {
        lock(); defer { unlock() }
        return body()
    }
}

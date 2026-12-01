import Foundation
import SwiftUI

@MainActor
final class AppState: ObservableObject {
    // 登录态
    @Published var me: ChatUser?
    @Published var booted = false
    @Published var loggedIn = false

    // 数据
    @Published var friends: [ChatUser] = []
    @Published var rooms: [ChatRoom] = []
    @Published var requests: [FriendRequest] = []
    @Published var onlineIDs: Set<String> = []
    @Published var onlineUsers: [ChatUser] = []   // 管理员面板与大厅人数用
    @Published var conversations: [Conversation] = []
    @Published var messages: [ChatMessage] = []
    @Published var active: Conversation?

    // 弹窗路由
    enum Sheet: Identifiable {
        case verify, addFriend, createRoom, joinRoom, friendPick, settings, admin
        case members(String), profile(String), shareRoom(String)
        var id: String {
            switch self {
            case .verify: return "verify"
            case .addFriend: return "addFriend"
            case .createRoom: return "createRoom"
            case .joinRoom: return "joinRoom"
            case .friendPick: return "friendPick"
            case .settings: return "settings"
            case .admin: return "admin"
            case .members(let s): return "members:" + s
            case .profile(let s): return "profile:" + s
            case .shareRoom(let s): return "shareRoom:" + s
            }
        }
    }
    @Published var sheet: Sheet?

    // UI 状态
    @Published var sideTab: String = "chats"       // chats / friends / rooms
    @Published var showChat = false                 // iPhone 单栏：是否进入聊天页
    @Published var toast: String = ""
    @Published var typingText: String = ""
    @Published var connected = false

    // 认证表单状态
    @Published var captchaId: String?
    @Published var captchaQuestion: String = ""
    @Published var phoneCode: String?

    private var toastTask: Task<Void, Never>?
    private var typingTask: Task<Void, Never>?

    var isVerified: Bool { me?.verified == true }
    var isMinor: Bool { me?.isMinor == true }
    var isAdmin: Bool { me?.isAdmin == true }

    // 大厅在线人数文案（与网页端一致）
    private func lobbySubText() -> String { "\(onlineUsers.count) 人在线 · 实时" }

    // 管理后台地址：与网页端 /admin 保持同一入口，网关要求带 sharecode
    func adminURL() -> URL {
        var c = URLComponents(string: Config.server + "/admin")!
        c.queryItems = [URLQueryItem(name: "sharecode", value: Config.shareCode)]
        return c.url!
    }

    // MARK: - 启动

    func boot() async {
        if !Config.token.isEmpty {
            do {
                let r: MeResponse = try await APIClient.request("/api/me")
                apply(LoginResult(user: r.user, token: Config.token))
            } catch {
                Config.token = ""
            }
        }
        booted = true
    }

    private struct LoginResult { let user: ChatUser; let token: String }
    private func apply(_ result: LoginResult) {
        Config.token = result.token
        me = result.user
        loggedIn = true
        Task { await enterApp() }
    }

    // MARK: - 认证

    func fetchCaptcha() async {
        do {
            let c: CaptchaResponse = try await APIClient.request("/api/captcha")
            captchaId = c.id
            captchaQuestion = c.question
        } catch { showToast(error.localizedDescription) }
    }

    func login(username: String, password: String, captchaAnswer: String) async {
        guard let cid = captchaId else { showToast("请先点击获取验证码题目"); return }
        do {
            let r: TokenResponse = try await APIClient.request("/api/login", method: "POST", body: [
                "username": username, "password": password,
                "captchaId": cid, "captchaAnswer": captchaAnswer
            ])
            apply(LoginResult(user: r.user, token: r.token))
        } catch { showToast(error.localizedDescription) }
    }

    func register(username: String, password: String, nickname: String, captchaAnswer: String) async {
        guard let cid = captchaId else { showToast("请先点击获取验证码题目"); return }
        do {
            let r: TokenResponse = try await APIClient.request("/api/register", method: "POST", body: [
                "username": username, "password": password, "nickname": nickname,
                "captchaId": cid, "captchaAnswer": captchaAnswer
            ])
            apply(LoginResult(user: r.user, token: r.token))
        } catch { showToast(error.localizedDescription) }
    }

    func requestPhoneCode(_ phone: String) async {
        do {
            let r: PhoneCodeResponse = try await APIClient.request("/api/phone/code", method: "POST", body: ["phone": phone])
            phoneCode = r.code
            showToast("验证码：\(r.code)（演示版）")
        } catch { showToast(error.localizedDescription) }
    }

    func phoneLogin(phone: String, code: String) async {
        do {
            let r: TokenResponse = try await APIClient.request("/api/phone/login", method: "POST", body: ["phone": phone, "code": code])
            apply(LoginResult(user: r.user, token: r.token))
        } catch { showToast(error.localizedDescription) }
    }

    func verifyIdentity(_ idNumber: String) async -> Bool {
        do {
            let r: VerifyResponse = try await APIClient.request("/api/verify-identity", method: "POST", body: ["idNumber": idNumber])
            Config.token = r.token
            me?.verified = r.verified
            me?.isMinor = r.isMinor
            showToast(r.message ?? "认证成功")
            reconnectSocket()
            return true
        } catch { showToast(error.localizedDescription); return false }
    }

    func logout() {
        SocketManager.shared.stop()
        Config.token = ""
        me = nil
        loggedIn = false
        messages = []
        active = nil
        showChat = false
    }

    // MARK: - 进入应用 / 数据加载

    private func enterApp() async {
        await loadData()
        connectSocket()
        await openLobby()
    }

    func loadData() async {
        do {
            async let f: FriendsResponse = APIClient.request("/api/friends")
            async let rm: RoomsResponse = APIClient.request("/api/rooms")
            async let q: RequestsResponse = APIClient.request("/api/friend-requests")
            let fr = try await f
            let ro = try await rm
            let rq = try await q
            friends = fr.friends
            rooms = ro.rooms
            requests = rq.incoming
            buildConversations()
        } catch { showToast(error.localizedDescription) }
    }

    private func buildConversations() {
        var list: [Conversation] = [Conversation(id: "lobby", kind: .lobby, name: "公共大厅", sub: lobbySubText(), avatar: "✈️")]
        for f in friends {
            list.append(Conversation(id: f.id, kind: .dm, name: f.displayName,
                                     sub: f.online == true ? "在线" : "离线", avatar: f.initial, online: f.online == true))
        }
        for r in rooms {
            list.append(Conversation(id: r.id, kind: .room, name: r.name, sub: "\(r.memberCount) 位成员", avatar: "👥"))
        }
        conversations = list
    }

    // MARK: - Socket 事件

    func connectSocket() {
        let sm = SocketManager.shared
        sm.onStatus = { [weak self] ok in
            Task { @MainActor in
                self?.connected = ok
                if ok { self?.subscribeActive() }
            }
        }
        sm.onEvent = { [weak self] name, args in
            Task { @MainActor in self?.handleEvent(name: name, args: args) }
        }
        sm.connect()
    }

    func reconnectSocket() { SocketManager.shared.stop(); connectSocket() }

    private func handleEvent(name: String, args: [Any]) {
        switch name {
        case "online", "presence":
            guard let d = args.first as? [String: Any], let arr = d["online"] as? [[String: Any]] else { return }
            if let data = try? JSONSerialization.data(withJSONObject: arr),
               let users = try? JSONDecoder().decode([ChatUser].self, from: data) {
                onlineUsers = users
            }
            onlineIDs = Set(onlineUsers.map { $0.id })
            for i in friends.indices { friends[i].online = onlineIDs.contains(friends[i].id) }
            buildConversations()

        case "message":
            guard let d = args.first as? [String: Any],
                  let data = try? JSONSerialization.data(withJSONObject: d),
                  let msg = (try? JSONDecoder().decode(ChatMessage.self, from: data)) else { return }
            if isForActive(msg) {
                if !messages.contains(where: { $0.id == msg.id }) {
                    messages.append(msg)
                }
            } else {
                showToast("收到新消息")
            }

        case "typing":
            guard let d = args.first as? [String: Any] else { return }
            let nickname = d["nickname"] as? String ?? "有人"
            typingText = nickname + " 正在输入…"
            typingTask?.cancel()
            typingTask = Task { @MainActor in
                try? await Task.sleep(nanoseconds: 1_800_000_000)
                if !Task.isCancelled { typingText = "" }
            }

        case "friend-request":
            showToast("收到新的好友请求")
            Task { await loadData() }
        case "friend-accepted":
            showToast("对方接受了你的好友请求")
            Task { await loadData() }
        default:
            break
        }
    }

    func subscribeActive() {
        guard let a = active else { return }
        switch a.kind {
        case .lobby: SocketManager.shared.emit("subscribe", [["scope": "lobby"]])
        case .dm: SocketManager.shared.emit("subscribe", [["scope": "dm", "peer": a.id]])
        case .room: SocketManager.shared.emit("subscribe", [["scope": "room", "roomId": a.id]])
        }
    }

    private func isForActive(_ m: ChatMessage) -> Bool {
        guard let a = active else { return false }
        switch a.kind {
        case .lobby: return m.scope == "lobby"
        case .dm: return m.scope == "dm" && (m.from == a.id || m.to == a.id)
        case .room: return m.scope == "room" && m.room == a.id
        }
    }

    // MARK: - 会话操作

    func openLobby() async { await open(Conversation(id: "lobby", kind: .lobby, name: "公共大厅", sub: lobbySubText(), avatar: "✈️")) }

    func openDM(_ f: ChatUser) async {
        await open(Conversation(id: f.id, kind: .dm, name: f.displayName, sub: f.online == true ? "在线" : "离线", avatar: f.initial, online: f.online == true))
    }

    func openRoom(_ r: ChatRoom) async {
        await open(Conversation(id: r.id, kind: .room, name: r.name, sub: "\(r.memberCount) 位成员", avatar: "👥"))
    }

    func open(_ c: Conversation) async {
        active = c
        showChat = true
        subscribeActive()
        var query: [String: String] = [:]
        switch c.kind {
        case .lobby: query["scope"] = "lobby"
        case .dm: query["scope"] = "dm"; query["peer"] = c.id
        case .room: query["scope"] = "room"; query["roomId"] = c.id
        }
        do {
            let h: HistoryResponse = try await APIClient.request("/api/history", query: query)
            messages = h.messages
        } catch { showToast(error.localizedDescription) }
    }

    func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let a = active else { return }
        guard isVerified else { showToast("请先完成实名认证后再发消息"); return }
        var payload: [String: Any] = ["text": trimmed]
        switch a.kind {
        case .lobby: payload["scope"] = "lobby"
        case .dm: payload["scope"] = "dm"; payload["to"] = a.id
        case .room: payload["scope"] = "room"; payload["roomId"] = a.id
        }
        SocketManager.shared.emit("send", [payload]) { [weak self] res in
            guard let self = self, let d = res.first as? [String: Any] else { return }
            Task { @MainActor in
                if let err = d["error"] as? String {
                    if err == "need-verify" { self.showToast(d["message"] as? String ?? "请先完成实名认证") }
                    else { self.showToast("发送失败：\(err)") }
                }
            }
        }
    }

    func emitTyping() {
        guard let a = active else { return }
        switch a.kind {
        case .lobby: SocketManager.shared.emit("typing", [["scope": "lobby"]])
        case .dm: SocketManager.shared.emit("typing", [["scope": "dm", "peer": a.id]])
        case .room: SocketManager.shared.emit("typing", [["scope": "room", "roomId": a.id]])
        }
    }

    // MARK: - 好友 / 群聊

    func addFriend(account: String) async {
        do {
            let u: UsersResponse = try await APIClient.request("/api/users")
            guard let target = u.users.first(where: { $0.username.lowercased() == account.lowercased() }) else {
                showToast("找不到这个账号"); return
            }
            let _: OkResponse = try await APIClient.request("/api/friend-request", method: "POST", body: ["to": target.id])
            showToast("好友请求已发送")
        } catch { showToast(error.localizedDescription) }
    }

    func respondRequest(_ id: String, accept: Bool) async {
        do {
            let _: OkResponse = try await APIClient.request("/api/friend-request/\(id)/\(accept ? "accept" : "reject")", method: "POST")
            await loadData()
            showToast(accept ? "已添加为好友" : "已忽略")
        } catch { showToast(error.localizedDescription) }
    }

    func createRoom(name: String) async {
        do {
            let r: RoomResponse = try await APIClient.request("/api/rooms", method: "POST", body: ["name": name])
            await loadData()
            await openRoom(r.room)
            showToast("群已创建 · 群号 \(String(r.room.id.prefix(8)))")
        } catch { showToast(error.localizedDescription) }
    }

    func joinRoom(id: String) async {
        do {
            let _: OkResponse = try await APIClient.request("/api/rooms/\(id)/join", method: "POST")
            await loadData()
            if let r = rooms.first(where: { $0.id == id }) { await openRoom(r) }
            showToast("已加入群聊")
        } catch { showToast(error.localizedDescription) }
    }

    func roomMembers(_ id: String) async -> [ChatUser] {
        do {
            let r: MembersResponse = try await APIClient.request("/api/rooms/\(id)/members")
            return r.members
        } catch { showToast(error.localizedDescription); return [] }
    }

    func profile(for id: String) async -> ChatUser? {
        if let f = friends.first(where: { $0.id == id }) { return f }
        do {
            let u: UsersResponse = try await APIClient.request("/api/users")
            return u.users.first(where: { $0.id == id })
        } catch { return nil }
    }

    func addFriendByID(_ id: String) async {
        do {
            let _: OkResponse = try await APIClient.request("/api/friend-request", method: "POST", body: ["to": id])
            showToast("好友请求已发送")
        } catch { showToast(error.localizedDescription) }
    }

    // MARK: - Toast

    func showToast(_ s: String) {
        toast = s
        toastTask?.cancel()
        toastTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_200_000_000)
            if !Task.isCancelled { toast = "" }
        }
    }
}

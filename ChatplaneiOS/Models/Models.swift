import Foundation

// MARK: - 用户

struct ChatUser: Codable, Identifiable, Equatable, Hashable {
    let id: String
    var username: String = ""
    var nickname: String = ""
    var avatar: String = ""
    var verified: Bool?
    var isMinor: Bool?
    var isAdmin: Bool?      // 与网页端 /api/me 对齐，仅布尔，不含后台凭证
    var online: Bool?

    var displayName: String { nickname.isEmpty ? (username.isEmpty ? "用户" : username) : nickname }
    var initial: String {
        let s = avatar.isEmpty ? displayName : avatar
        return String(s.prefix(1)).uppercased()
    }
}

// MARK: - 消息

struct ChatMessage: Codable, Identifiable, Equatable {
    let id: String
    var scope: String = "lobby"
    var room: String?
    var to: String?
    let from: String
    var text: String = ""
    var createdAt: Int64 = 0
    var fromUser: ChatUser?

    var timeText: String {
        let d = Date(timeIntervalSince1970: Double(createdAt) / 1000.0)
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f.string(from: d)
    }
}

// MARK: - 群聊

struct ChatRoom: Codable, Identifiable, Equatable {
    let id: String
    var name: String = ""
    var memberCount: Int = 0
    var createdBy: String = ""
}

// MARK: - 好友请求

struct FriendRequest: Codable, Identifiable, Equatable {
    let id: String
    var from: ChatUser
    var createdAt: Int64 = 0
}

// MARK: - 会话（侧栏条目）

struct Conversation: Identifiable, Equatable, Hashable {
    enum Kind: String { case lobby, dm, room }
    let id: String
    let kind: Kind
    var name: String = ""
    var sub: String = ""
    var avatar: String = ""
    var online: Bool = false
}

// MARK: - API 响应包装

struct TokenResponse: Codable { let token: String; let user: ChatUser }
struct MeResponse: Codable { let user: ChatUser }
struct UsersResponse: Codable { let users: [ChatUser] }
struct FriendsResponse: Codable { let friends: [ChatUser] }
struct RequestsResponse: Codable { let incoming: [FriendRequest] }
struct RoomsResponse: Codable { let rooms: [ChatRoom] }
struct RoomResponse: Codable { let room: ChatRoom }
struct MembersResponse: Codable { let members: [ChatUser] }
struct HistoryResponse: Codable { let messages: [ChatMessage] }
struct CaptchaResponse: Codable { let id: String; let question: String }
struct PhoneCodeResponse: Codable { let ok: Bool?; let code: String; let dev: Bool? }
struct VerifyResponse: Codable {
    let ok: Bool?
    let verified: Bool
    let isMinor: Bool
    let token: String
    let message: String?
}
struct OkResponse: Codable { let ok: Bool? }
struct ErrorResponse: Codable { let error: String? }

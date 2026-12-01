import SwiftUI
import UIKit

struct SheetHost: View {
    @EnvironmentObject var app: AppState
    let sheet: AppState.Sheet

    var body: some View {
        Group {
            switch sheet {
            case .verify: VerifySheet()
            case .addFriend: AddFriendSheet()
            case .createRoom: CreateRoomSheet()
            case .joinRoom: JoinRoomSheet()
            case .friendPick: FriendPickSheet()
            case .settings: SettingsSheet()
            case .admin: AdminSheet()
            case .members(let id): MembersSheet(roomID: id)
            case .profile(let id): ProfileSheet(userID: id)
            case .shareRoom(let id): ShareRoomSheet(roomID: id)
            }
        }
        .environmentObject(app)
    }
}

// MARK: - 通用弹窗容器
struct SheetBox<Content: View>: View {
    let title: String
    @Environment(\.dismiss) var dismiss
    let content: Content
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title; self.content = content()
    }
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) { content }.padding(20)
            }
            .navigationTitle(title).navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("关闭") { dismiss() }.foregroundColor(Color(hex: "#2f7dff"))
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

// MARK: - 实名认证
struct VerifySheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    @State private var idNumber = ""
    @State private var busy = false

    var body: some View {
        SheetBox(title: "实名认证") {
            if app.isMinor {
                banner("🛡️ 未成年人模式已开启 · 敏感内容已自动过滤", bg: "#fff6e0", fg: "#a86a00")
            } else if app.isVerified {
                banner("✓ 已完成实名认证（成年人）", bg: "#e8f8f0", fg: "#14794a")
            }
            Text("为保障安全，发送消息前需完成实名认证。身份证号仅用于当场判断是否成年，服务端不保存、不记录、不上传第三方，认证后只保留「成年/未成年」结果。")
                .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8")).lineSpacing(4)
            TextField("请输入 18 位身份证号", text: $idNumber)
                .textFieldStyle(CPFieldStyle()).autocapitalization(.none).disableAutocorrection(true)
            Button {
                guard idNumber.count == 18 else { app.showToast("请输入 18 位身份证号"); return }
                busy = true
                Task {
                    let ok = await app.verifyIdentity(idNumber)
                    busy = false
                    if ok { dismiss() }
                }
            } label: {
                HStack {
                    if busy { ProgressView().tint(.white) }
                    Text("提交认证").font(.system(size: 15, weight: .semibold))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 12).foregroundColor(.white)
                .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                           startPoint: .leading, endPoint: .trailing)).cornerRadius(12)
            }.disabled(busy)
        }
    }

    private func banner(_ s: String, bg: String, fg: String) -> some View {
        Text(s).font(.system(size: 13)).foregroundColor(Color(hex: fg))
            .frame(maxWidth: .infinity).padding(10).background(Color(hex: bg)).cornerRadius(10)
    }
}

// MARK: - 加好友
struct AddFriendSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    @State private var account = ""
    var body: some View {
        SheetBox(title: "添加好友") {
            Text("输入对方的账号（用户名），发送好友请求。")
                .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            TextField("例如：alice", text: $account).textFieldStyle(CPFieldStyle())
                .autocapitalization(.none).disableAutocorrection(true)
            Button {
                guard !account.isEmpty else { return }
                Task { await app.addFriend(account: account); dismiss() }
            } label: {
                Text("发送请求").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
            }
        }
    }
}

// MARK: - 建群
struct CreateRoomSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    @State private var name = ""
    var body: some View {
        SheetBox(title: "创建群聊") {
            Text("建好后把群号发给朋友，他们可以输入群号加入。")
                .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            TextField("群名称", text: $name).textFieldStyle(CPFieldStyle())
            Button {
                guard !name.isEmpty else { return }
                Task { await app.createRoom(name: name); dismiss() }
            } label: {
                Text("创建").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
            }
            Button { dismiss(); app.sheet = .joinRoom } label: {
                Text("已有群号？加入群").font(.system(size: 13)).foregroundColor(Color(hex: "#2f7dff"))
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#dbe7f7"), lineWidth: 1))
            }
        }
    }
}

// MARK: - 加群
struct JoinRoomSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    @State private var id = ""
    var body: some View {
        SheetBox(title: "加入群聊") {
            Text("输入朋友分享的完整群号。").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            TextField("完整群号", text: $id).textFieldStyle(CPFieldStyle()).autocapitalization(.none)
            Button {
                guard !id.isEmpty else { return }
                Task { await app.joinRoom(id: id); dismiss() }
            } label: {
                Text("加入").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
            }
        }
    }
}

// MARK: - 选择好友聊天
struct FriendPickSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    var body: some View {
        SheetBox(title: "选择一个好友聊天") {
            if app.friends.isEmpty {
                Text("你还没有好友。点「+ 好友」输入对方账号，或在大厅点头像添加。")
                    .font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8")).padding(.vertical, 20)
            } else {
                ForEach(app.friends) { f in
                    Button {
                        dismiss()
                        Task { await app.openDM(f) }
                    } label: {
                        HStack(spacing: 11) {
                            Avatar(text: f.initial, size: 40, online: f.online == true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(f.displayName).font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: "#15294a"))
                                Text(f.online == true ? "● 在线" : "离线 · @\(f.username)").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(Color(hex: "#6b83a8"))
                        }
                        .padding(9).background(Color(hex: "#f1f7ff")).cornerRadius(12)
                    }
                }
            }
        }
    }
}

// MARK: - 管理员面板（仅管理员可见）
struct AdminSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss

    var body: some View {
        SheetBox(title: "🛡️ 管理员") {
            Text("当前身份：@\(app.me?.username ?? "")")
                .font(.system(size: 13, weight: .semibold)).foregroundColor(Color(hex: "#6d3fc4"))
            Text("你在聊天中拥有管理员专属入口，可快速进入后台，或查看当前在线用户。")
                .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))

            Link(destination: app.adminURL()) {
                Text("打开管理后台").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12)
                    .background(LinearGradient(colors: [Color(hex: "#7a46c9"), Color(hex: "#5b9bff")],
                                               startPoint: .leading, endPoint: .trailing)).cornerRadius(12)
            }

            Text("在线用户（\(app.onlineUsers.count)）")
                .font(.system(size: 12, weight: .semibold)).foregroundColor(Color(hex: "#6b83a8"))
            if app.onlineUsers.isEmpty {
                Text("当前没有其他在线用户")
                    .font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8")).padding(.vertical, 12)
            } else {
                ForEach(app.onlineUsers) { u in
                    Button {
                        dismiss()
                        Task { await app.openDM(u) }
                    } label: {
                        HStack(spacing: 11) {
                            Avatar(text: u.initial, size: 38, online: true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(u.displayName).font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: "#15294a"))
                                Text("@\(u.username)").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(Color(hex: "#6b83a8"))
                        }
                        .padding(9).background(Color(hex: "#f8f4ff")).cornerRadius(12)
                    }
                }
            }

            Button { dismiss() } label: {
                Text("关闭").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
                    .frame(maxWidth: .infinity).padding(.vertical, 10)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#dbe7f7"), lineWidth: 1))
            }
        }
    }
}

// MARK: - 群成员
struct MembersSheet: View {
    @EnvironmentObject var app: AppState
    let roomID: String
    @State private var members: [ChatUser] = []
    var body: some View {
        SheetBox(title: "群成员") {
            if members.isEmpty {
                Text("暂无成员").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8")).padding(.vertical, 20)
            } else {
                ForEach(members) { m in
                    HStack(spacing: 11) {
                        Avatar(text: m.initial, size: 38)
                        Text(m.displayName).font(.system(size: 14)).foregroundColor(Color(hex: "#15294a"))
                    }.padding(.vertical, 4)
                }
            }
        }
        .task { members = await app.roomMembers(roomID) }
    }
}

// MARK: - 用户资料卡
struct ProfileSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    let userID: String
    @State private var user: ChatUser?
    var body: some View {
        SheetBox(title: "用户资料") {
            VStack(spacing: 10) {
                Avatar(text: user?.initial ?? "?", size: 72)
                Text(user?.displayName ?? "用户").font(.system(size: 20, weight: .semibold))
                Text("@\(user?.username ?? userID)").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
                if let u = user {
                    if app.friends.contains(where: { $0.id == u.id }) {
                        Button {
                            dismiss()
                            Task { await app.openDM(u) }
                        } label: {
                            Text("发消息").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
                        }
                    } else {
                        Button {
                            Task { await app.addFriendByID(u.id); dismiss() }
                        } label: {
                            Text("+ 加为好友").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
                        }
                    }
                }
            }.frame(maxWidth: .infinity).padding(.vertical, 10)
        }
        .task { user = await app.profile(for: userID) }
    }
}

// MARK: - 分享群号
struct ShareRoomSheet: View {
    @EnvironmentObject var app: AppState
    let roomID: String
    var body: some View {
        SheetBox(title: "群号") {
            Text("把下面群号发给朋友，在「建群」里点「加入群」输入即可。")
                .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            TextField("", text: .constant(roomID)).textFieldStyle(CPFieldStyle())
            Button { UIPasteboard.general.string = roomID; app.showToast("群号已复制") } label: {
                Text("复制群号").font(.system(size: 15, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 12).background(Color(hex: "#2f7dff")).cornerRadius(12)
            }
        }
    }
}

// MARK: - 设置 / 关于
struct SettingsSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) var dismiss
    @State private var server = Config.server
    @State private var share = Config.shareCode

    var body: some View {
        SheetBox(title: "设置 / 关于") {
            VStack(alignment: .leading, spacing: 8) {
                Text("Chatplane v1.0 · iOS").font(.system(size: 13, weight: .semibold))
                Text("账号：@\(app.me?.username ?? "")").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                Text("实名状态：\(app.isMinor ? "🛡️ 未成年模式" : (app.isVerified ? "✓ 已实名（成年）" : "未实名 · 无法发消息"))")
                    .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            }
            Divider().padding(.vertical, 4)
            Text("服务端地址").font(.system(size: 12, weight: .semibold))
            TextField("https://…", text: $server).textFieldStyle(CPFieldStyle()).autocapitalization(.none).disableAutocorrection(true)
            Text("分享码 sharecode").font(.system(size: 12, weight: .semibold))
            TextField("分享码", text: $share).textFieldStyle(CPFieldStyle()).autocapitalization(.none)
            Button {
                Config.server = server.trimmingCharacters(in: .whitespacesAndNewlines)
                Config.shareCode = share.trimmingCharacters(in: .whitespacesAndNewlines)
                app.reconnectSocket()
                app.showToast("已切换服务端并重连")
                dismiss()
            } label: {
                Text("保存并重连").font(.system(size: 14, weight: .semibold)).foregroundColor(.white)
                    .frame(maxWidth: .infinity).padding(.vertical, 11).background(Color(hex: "#00b4d8")).cornerRadius(11)
            }
            Divider().padding(.vertical, 4)
            if app.isAdmin {
                Button { dismiss(); app.sheet = .admin } label: {
                    Text("🛡️ 管理员中心 / 管理后台")
                        .font(.system(size: 13, weight: .medium)).foregroundColor(Color(hex: "#6d3fc4"))
                        .frame(maxWidth: .infinity).padding(.vertical, 11).background(Color(hex: "#f5efff")).cornerRadius(11)
                }
            }
            Button { dismiss(); app.sheet = .verify } label: {
                Text("🪪 \(app.isVerified ? "查看实名状态" : "实名认证（发消息前必做）")")
                    .font(.system(size: 13)).foregroundColor(Color(hex: "#15294a"))
                    .frame(maxWidth: .infinity).padding(.vertical, 11).background(Color(hex: "#f1f7ff")).cornerRadius(11)
            }
            Button { app.logout() } label: {
                Text("退出登录").font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: "#ff5d73"))
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                    .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(hex: "#ffc2cb"), lineWidth: 1))
            }
        }
    }
}

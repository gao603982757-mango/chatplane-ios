import SwiftUI

struct MainView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.horizontalSizeClass) var sizeClass

    private var regular: Bool { sizeClass == .regular }

    var body: some View {
        GeometryReader { geo in
            let wide = regular || geo.size.width > 700
            HStack(spacing: 0) {
                if wide {
                    SidebarView().frame(width: min(340, geo.size.width * 0.36))
                    Divider()
                    ChatView()
                } else {
                    if !app.showChat { SidebarView().frame(width: geo.size.width) }
                    else { ChatView().frame(width: geo.size.width) }
                }
            }
        }
        .background(Color(hex: "#eaf3ff").ignoresSafeArea())
    }
}

// MARK: - 侧栏
struct SidebarView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        VStack(spacing: 0) {
            header
            tabs
            lobbyEntry
            adminEntry
            list
            addBar
        }
        .background(Color.white)
    }

    private var header: some View {
        HStack(spacing: 11) {
            Avatar(text: app.me?.initial ?? "C", size: 42)
            VStack(alignment: .leading, spacing: 3) {
                Text(app.me?.displayName ?? "我").font(.system(size: 16, weight: .semibold))
                HStack(spacing: 6) {
                    Circle().fill(Color(hex: "#21c07a")).frame(width: 7, height: 7)
                    Text(app.connected ? "在线" : "连接中…").font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
                }
                verifyBadge
                if app.isAdmin {
                    Text("🛡️ 管理员").font(.system(size: 10)).foregroundColor(Color(hex: "#6d3fc4"))
                        .padding(.horizontal, 7).padding(.vertical, 2).background(Color(hex: "#f0e7ff")).cornerRadius(9)
                }
            }
            Spacer()
            if app.isAdmin {
                Button { app.sheet = .admin } label: {
                    Image(systemName: "shield.fill").font(.system(size: 17)).foregroundColor(Color(hex: "#7a46c9"))
                }
            }
            Button { app.sheet = .settings } label: {
                Image(systemName: "ellipsis").font(.system(size: 18)).foregroundColor(Color(hex: "#6b83a8"))
            }
        }
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 10)
    }

    @ViewBuilder
    private var verifyBadge: some View {
        if app.isMinor {
            Text("🛡️ 未成年模式").font(.system(size: 10)).foregroundColor(Color(hex: "#b26a00"))
                .padding(.horizontal, 7).padding(.vertical, 2).background(Color(hex: "#fff2d9")).cornerRadius(9)
        } else if app.isVerified {
            Text("✓ 已实名").font(.system(size: 10)).foregroundColor(Color(hex: "#177a4d"))
                .padding(.horizontal, 7).padding(.vertical, 2).background(Color(hex: "#e3f8ee")).cornerRadius(9)
        } else {
            Button { app.sheet = .verify } label: {
                Text("未实名 · 点此认证").font(.system(size: 10)).foregroundColor(Color(hex: "#c2293e"))
                    .padding(.horizontal, 7).padding(.vertical, 2).background(Color(hex: "#ffe9ec")).cornerRadius(9)
            }
        }
    }

    private var tabs: some View {
        HStack(spacing: 0) {
            tab("消息", "chats")
            tab("好友", "friends")
            tab("群聊", "rooms")
        }
        .padding(.horizontal, 14)
        .overlay(VStack(spacing: 0) { Spacer(); Divider() })
    }

    private func tab(_ title: String, _ id: String) -> some View {
        Button {
            withAnimation { app.sideTab = id }
        } label: {
            VStack(spacing: 6) {
                HStack(spacing: 4) {
                    Text(title)
                    if id == "friends" && !app.requests.isEmpty {
                        Text("\(app.requests.count)").font(.system(size: 9, weight: .bold)).foregroundColor(.white)
                            .padding(.horizontal, 5).padding(.vertical, 1).background(Color(hex: "#ff5d73")).cornerRadius(8)
                    }
                }
                .font(.system(size: 14, weight: app.sideTab == id ? .semibold : .regular))
                .foregroundColor(app.sideTab == id ? Color(hex: "#15294a") : Color(hex: "#6b83a8"))
                Rectangle().fill(app.sideTab == id ? Color(hex: "#2f7dff") : Color.clear)
                    .frame(height: 2).cornerRadius(1).padding(.horizontal, 18)
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.top, 8)
    }

    private var lobbyEntry: some View {
        Button { Task { await app.openLobby() } } label: {
            HStack(spacing: 10) {
                Text("✈️").font(.system(size: 20))
                VStack(alignment: .leading, spacing: 2) {
                    Text("公共大厅").font(.system(size: 14, weight: .semibold)).foregroundColor(Color(hex: "#15294a"))
                    Text("所有人都能聊").font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(11)
            .background(LinearGradient(colors: [Color(hex: "#e3f0ff"), Color(hex: "#dff7ff")],
                                       startPoint: .leading, endPoint: .trailing))
            .cornerRadius(14)
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: "#bcd8f7"), lineWidth: 1))
        }
        .padding(.horizontal, 14).padding(.top, 10)
    }

    @ViewBuilder
    private var adminEntry: some View {
        if app.isAdmin {
            Button { app.sheet = .admin } label: {
                HStack(spacing: 10) {
                    Text("🛡️").font(.system(size: 20))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("管理员").font(.system(size: 14, weight: .semibold)).foregroundColor(Color(hex: "#15294a"))
                        Text("管理后台 · 在线用户").font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(11)
                .background(LinearGradient(colors: [Color(hex: "#f1e9ff"), Color(hex: "#e7f0ff")],
                                           startPoint: .leading, endPoint: .trailing))
                .cornerRadius(14)
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: "#d8c2ff"), lineWidth: 1))
            }
            .padding(.horizontal, 14).padding(.top, 6)
        }
    }

    @ViewBuilder
    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 2) {
                if app.sideTab == "friends" {
                    if !app.requests.isEmpty {
                        Section {
                            ForEach(app.requests) { r in
                                requestCard(r)
                            }
                        }
                    }
                    if app.friends.isEmpty && app.requests.isEmpty {
                        emptyText("还没有好友\n点下方「加好友」输入对方账号")
                    } else {
                        ForEach(app.friends) { f in
                            friendRow(f)
                        }
                    }
                } else {
                    let items = app.conversations.filter { c in
                        app.sideTab == "rooms" ? c.kind == .room : (c.kind == .lobby || c.kind == .dm)
                    }
                    if items.isEmpty {
                        emptyText(app.sideTab == "rooms" ? "还没有群聊\n点下方「建群」创建一个" : "没有会话")
                    } else {
                        ForEach(items) { c in convRow(c) }
                    }
                }
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
        }
    }

    private func emptyText(_ s: String) -> some View {
        Text(s).font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
            .multilineTextAlignment(.center).lineSpacing(6).padding(.vertical, 40)
    }

    private func requestCard(_ r: FriendRequest) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text("**\(r.from.displayName)** 想加你好友").font(.system(size: 13))
            HStack(spacing: 8) {
                Button { Task { await app.respondRequest(r.id, accept: true) } } label: {
                    Text("接受").font(.system(size: 13, weight: .medium)).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding(.vertical, 7).background(Color(hex: "#2f7dff")).cornerRadius(8)
                }
                Button { Task { await app.respondRequest(r.id, accept: false) } } label: {
                    Text("忽略").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
                        .frame(maxWidth: .infinity).padding(.vertical, 7).background(Color(hex: "#f1f7ff")).cornerRadius(8)
                }
            }
        }
        .padding(12).background(Color(hex: "#f1f7ff")).cornerRadius(12).padding(.bottom, 6)
    }

    private func friendRow(_ f: ChatUser) -> some View {
        Button { Task { await app.openDM(f) } } label: {
            HStack(spacing: 11) {
                Avatar(text: f.initial, size: 40, online: f.online == true)
                VStack(alignment: .leading, spacing: 3) {
                    Text(f.displayName).font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: "#15294a"))
                    Text(f.online == true ? "● 在线" : "离线 · @\(f.username)").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                }
                Spacer()
            }
            .padding(9).cornerRadius(12)
        }
    }

    private func convRow(_ c: Conversation) -> some View {
        let isActive = app.active?.id == c.id && app.active?.kind == c.kind
        return Button { Task { await app.open(c) } } label: {
            HStack(spacing: 11) {
                Avatar(text: c.avatar, size: 40, online: c.online)
                VStack(alignment: .leading, spacing: 3) {
                    Text(c.name).font(.system(size: 14, weight: .medium)).foregroundColor(Color(hex: "#15294a"))
                    Text(c.sub).font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                }
                Spacer()
            }
            .padding(9).background(isActive ? Color(hex: "#f1f7ff") : Color.clear).cornerRadius(12)
        }
    }

    private var addBar: some View {
        HStack(spacing: 7) {
            addButton("💬 好友", .friendPick)
            addButton("+ 好友", .addFriend)
            addButton("+ 建群", .createRoom)
        }
        .padding(12)
        .overlay(VStack(spacing: 0) { Divider(); Spacer() })
    }

    private func addButton(_ title: String, _ sheet: AppState.Sheet) -> some View {
        Button { app.sheet = sheet } label: {
            Text(title).font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color(hex: "#dbe7f7"), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
        }
    }
}

// MARK: - 头像
struct Avatar: View {
    let text: String
    var size: CGFloat = 42
    var online: Bool = false
    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Text(text.isEmpty ? "?" : String(text.prefix(2)))
                .font(.system(size: size * 0.42, weight: .bold)).foregroundColor(.white)
                .frame(width: size, height: size)
                .background(LinearGradient(colors: [Color(hex: "#5b9bff"), Color(hex: "#00b4d8")],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(size * 0.3)
            if online {
                Circle().fill(Color(hex: "#21c07a")).frame(width: size * 0.26, height: size * 0.26)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2)).offset(x: 1, y: 1)
            }
        }
    }
}

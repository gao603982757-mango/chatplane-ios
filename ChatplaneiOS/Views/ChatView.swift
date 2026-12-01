import SwiftUI

struct ChatView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.horizontalSizeClass) var sizeClass
    @State private var draft = ""
    @State private var scrollID: String?

    private var showBack: Bool { sizeClass != .regular }

    var body: some View {
        VStack(spacing: 0) {
            header
            messagesArea
            typingBar
            composer
        }
        .background(LinearGradient(colors: [Color(hex: "#eaf4ff"), Color(hex: "#f5faff"), Color(hex: "#eef7ff")],
                                   startPoint: .top, endPoint: .bottom))
    }

    private var header: some View {
        HStack(spacing: 8) {
            if showBack {
                Button { app.showChat = false } label: {
                    Image(systemName: "chevron.left").font(.system(size: 18, weight: .semibold))
                        .foregroundColor(Color(hex: "#2f7dff")).frame(width: 28)
                }
            }
            Avatar(text: app.active?.avatar ?? "✈️", size: 34)
            VStack(alignment: .leading, spacing: 2) {
                Text(app.active?.name ?? "公共大厅").font(.system(size: 16, weight: .semibold))
                Text(app.active?.sub ?? "所有人 · 实时").font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
            }
            Spacer()
            Button { app.sheet = .settings } label: {
                Image(systemName: "arrow.clockwise").font(.system(size: 17)).foregroundColor(Color(hex: "#6b83a8"))
            }
            Button {
                if let id = app.active?.id, app.active?.kind == .room { app.sheet = .members(id) }
                else { app.showToast(app.active?.kind == .dm ? "私聊：仅你与对方" : "公共大厅：所有人可见") }
            } label: {
                Image(systemName: "person.2").font(.system(size: 17)).foregroundColor(Color(hex: "#6b83a8"))
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 11)
        .background(Color.white)
        .overlay(VStack(spacing: 0) { Spacer(); Divider() })
    }

    private var messagesArea: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 14) {
                    if app.messages.isEmpty {
                        Text("还没有消息，打个招呼吧 👋").font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
                            .padding(.vertical, 30)
                    }
                    ForEach(app.messages) { m in messageRow(m) }
                }
                .padding(.horizontal, 16).padding(.vertical, 16)
            }
            .onChange(of: app.messages.count) { _, _ in
                if let last = app.messages.last?.id {
                    withAnimation { proxy.scrollTo(last, anchor: .bottom) }
                }
            }
            .onAppear {
                if let last = app.messages.last?.id { proxy.scrollTo(last, anchor: .bottom) }
            }
        }
    }

    private func messageRow(_ m: ChatMessage) -> some View {
        let mine = m.from == app.me?.id
        let u = m.fromUser
        return HStack(alignment: .top, spacing: 9) {
            if !mine {
                Button { if let uid = u?.id { app.sheet = .profile(uid) } } label: {
                    Avatar(text: u?.initial ?? "?", size: 34)
                }
            }
            VStack(alignment: mine ? .trailing : .leading, spacing: 4) {
                HStack(spacing: 7) {
                    if !mine {
                        Button { if let uid = u?.id { app.sheet = .profile(uid) } } label: {
                            Text(u?.displayName ?? "用户").font(.system(size: 11, weight: .semibold)).foregroundColor(Color(hex: "#4a6796"))
                        }
                    }
                    Text(m.timeText).font(.system(size: 10)).foregroundColor(Color(hex: "#6b83a8"))
                }
                Text(m.text)
                    .font(.system(size: 14)).lineSpacing(4)
                    .foregroundColor(mine ? .white : Color(hex: "#15294a"))
                    .padding(.horizontal, 13).padding(.vertical, 9)
                    .background(mine ? Color(hex: "#2f7dff") : Color.white)
                    .cornerRadius(12)
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(mine ? Color.clear : Color(hex: "#e3ecfa"), lineWidth: 1))
                    .shadow(color: Color(hex: "#2f7dff").opacity(0.07), radius: 5, y: 2)
                    .frame(maxWidth: 280, alignment: mine ? .trailing : .leading)
            }
            if mine { Avatar(text: app.me?.initial ?? "C", size: 34) }
        }
        .frame(maxWidth: .infinity, alignment: mine ? .trailing : .leading)
        .id(m.id)
    }

    private var typingBar: some View {
        Text(app.typingText.isEmpty ? " " : app.typingText)
            .font(.system(size: 12)).foregroundColor(Color(hex: "#6b83a8"))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).frame(height: 20)
    }

    private var composer: some View {
        HStack(spacing: 9) {
            TextField("说点什么…", text: $draft, axis: .vertical)
                .lineLimit(1...4)
                .textFieldStyle(CPFieldStyle())
                .onChange(of: draft) { _, _ in app.emitTyping() }
                .onSubmit { send() }
            Button { send() } label: {
                Image(systemName: "paperplane.fill").font(.system(size: 18)).foregroundColor(.white)
                    .frame(width: 44, height: 44)
                    .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                               startPoint: .topLeading, endPoint: .bottomTrailing))
                    .cornerRadius(12)
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(Color.white)
        .overlay(VStack(spacing: 0) { Divider(); Spacer() })
    }

    private func send() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        if !app.isVerified {
            app.showToast("请先完成实名认证后再发消息")
            app.sheet = .verify
            return
        }
        app.send(text)
        draft = ""
    }
}

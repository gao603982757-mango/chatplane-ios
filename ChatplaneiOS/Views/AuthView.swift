import SwiftUI
import UIKit

struct AuthView: View {
    @EnvironmentObject var app: AppState
    @State private var mode = 0   // 0 登录 / 1 注册 / 2 手机号
    @State private var username = ""
    @State private var password = ""
    @State private var nickname = ""
    @State private var captchaAnswer = ""
    @State private var phone = ""
    @State private var phoneCode = ""
    @State private var busy = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(hex: "#a9d4ff"), Color(hex: "#d8ecff"), Color(hex: "#eef7ff")],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 22) {
                    brand
                    card
                }
                .padding(.horizontal, 22)
                .padding(.vertical, 36)
            }
        }
    }

    private var brand: some View {
        VStack(spacing: 10) {
            Image(systemName: "paperplane.fill")
                .font(.system(size: 38))
                .foregroundColor(.white)
                .frame(width: 74, height: 74)
                .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                           startPoint: .topLeading, endPoint: .bottomTrailing))
                .cornerRadius(22)
                .shadow(color: Color(hex: "#2f7dff").opacity(0.45), radius: 14, y: 7)
            Text("Chatplane ✈").font(.system(size: 28, weight: .bold)).foregroundColor(Color(hex: "#15294a"))
            Text("让每一次对话都轻盈抵达").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
        }
    }

    private var card: some View {
        VStack(spacing: 16) {
            HStack(spacing: 4) {
                tab("登录", 0); tab("注册", 1); tab("手机号", 2)
            }
            .padding(4)
            .background(Color(hex: "#f1f7ff"))
            .cornerRadius(12)

            if mode == 2 {
                phoneForm
            } else {
                accountForm
            }
            Text("打开即用 · 大厅 / 私聊 / 群聊 全都有")
                .font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
                .padding(.top, 4)
        }
        .padding(24)
        .background(Color.white.opacity(0.92))
        .cornerRadius(24)
        .shadow(color: Color(hex: "#2f7dff").opacity(0.16), radius: 22, y: 12)
    }

    private func tab(_ title: String, _ value: Int) -> some View {
        Button {
            withAnimation { mode = value }
            UIApplication.shared.endEditing()
        } label: {
            Text(title).font(.system(size: 15, weight: mode == value ? .semibold : .regular))
                .frame(maxWidth: .infinity).padding(.vertical, 9)
                .foregroundColor(mode == value ? .white : Color(hex: "#6b83a8"))
                .background(mode == value ? Color(hex: "#2f7dff") : Color.clear)
                .cornerRadius(9)
        }
    }

    private var accountForm: some View {
        VStack(spacing: 13) {
            field("账号", text: $username, placeholder: "3-20 位字母/数字/下划线")
            if mode == 1 { field("昵称", text: $nickname, placeholder: "别人看到的名字（选填）") }
            field("密码", text: $password, placeholder: "至少 4 位", secure: true)
            VStack(alignment: .leading, spacing: 6) {
                Text("验证码").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
                HStack(spacing: 8) {
                    TextField("输入结果", text: $captchaAnswer)
                        .textFieldStyle(CPFieldStyle())
                    Button {
                        Task { await app.fetchCaptcha() }
                    } label: {
                        Text("获取题目").font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(hex: "#2f7dff"))
                            .padding(.horizontal, 12).padding(.vertical, 11)
                            .background(Color(hex: "#eaf2ff")).cornerRadius(10)
                    }
                }
                Text(app.captchaQuestion.isEmpty ? "很宽松，算错 ±1 也通过" : "题目：\(app.captchaQuestion)（±1 也通过）")
                    .font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
            }
            Button {
                busy = true
                Task {
                    if mode == 0 { await app.login(username: username, password: password, captchaAnswer: captchaAnswer) }
                    else { await app.register(username: username, password: password, nickname: nickname, captchaAnswer: captchaAnswer) }
                    busy = false
                }
            } label: {
                HStack {
                    if busy { ProgressView().tint(.white) }
                    Text(mode == 0 ? "登录" : "注册并登录").font(.system(size: 16, weight: .semibold))
                }
                .frame(maxWidth: .infinity).padding(.vertical, 13)
                .foregroundColor(.white)
                .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                           startPoint: .leading, endPoint: .trailing))
                .cornerRadius(12)
            }
            .disabled(busy)
        }
    }

    private var phoneForm: some View {
        VStack(spacing: 13) {
            field("手机号", text: $phone, placeholder: "11 位手机号")
                .keyboardType(.numberPad)
            VStack(alignment: .leading, spacing: 6) {
                Text("验证码").font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
                HStack(spacing: 8) {
                    TextField("4 位验证码", text: $phoneCode).textFieldStyle(CPFieldStyle())
                        .keyboardType(.numberPad)
                    Button {
                        Task { await app.requestPhoneCode(phone) }
                    } label: {
                        Text("获取验证码").font(.system(size: 13, weight: .medium))
                            .foregroundColor(Color(hex: "#2f7dff"))
                            .padding(.horizontal, 10).padding(.vertical, 11)
                            .background(Color(hex: "#eaf2ff")).cornerRadius(10)
                    }
                }
                Text(app.phoneCode.map { "验证码：\($0)（演示版直接显示）" } ?? "演示版：验证码会直接显示在上方提示里")
                    .font(.system(size: 11)).foregroundColor(Color(hex: "#6b83a8"))
            }
            Button {
                busy = true
                Task { await app.phoneLogin(phone: phone, code: phoneCode); busy = false }
            } label: {
                Text("手机号登录").font(.system(size: 16, weight: .semibold))
                    .frame(maxWidth: .infinity).padding(.vertical, 13).foregroundColor(.white)
                    .background(LinearGradient(colors: [Color(hex: "#2f7dff"), Color(hex: "#00b4d8")],
                                               startPoint: .leading, endPoint: .trailing))
                    .cornerRadius(12)
            }.disabled(busy)
        }
    }

    private func field(_ label: String, text: Binding<String>, placeholder: String, secure: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 13)).foregroundColor(Color(hex: "#6b83a8"))
            Group {
                if secure { SecureField(placeholder, text: text) }
                else { TextField(placeholder, text: text) }
            }
            .textFieldStyle(CPFieldStyle())
            .autocapitalization(.none)
            .disableAutocorrection(true)
        }
    }
}

struct CPFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .padding(.horizontal, 13).padding(.vertical, 11)
            .background(Color(hex: "#f1f7ff"))
            .cornerRadius(11)
            .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color(hex: "#dbe7f7"), lineWidth: 1))
    }
}

extension UIApplication {
    func endEditing() { sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil) }
}

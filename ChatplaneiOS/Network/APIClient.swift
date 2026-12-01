import Foundation

/// 轻量 REST 客户端，对齐 Web 端 api()：token 同时放 Authorization 头与 query（网关会剥离头）
enum APIClient {
    static func request<T: Decodable>(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        query: [String: String] = [:]
    ) async throws -> T {
        var req = URLRequest(url: Config.apiURL(path, query: query))
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !Config.token.isEmpty {
            req.setValue("Bearer " + Config.token, forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }

        let (data, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse else { throw APIError.invalidResponse }

        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
        if http.statusCode < 200 || http.statusCode >= 300 {
            let msg = json?["error"] as? String ?? "请求失败（\(http.statusCode)）"
            throw APIError.message(msg)
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            throw APIError.message("数据解析失败")
        }
    }
}

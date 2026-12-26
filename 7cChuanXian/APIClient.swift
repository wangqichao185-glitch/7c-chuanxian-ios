import Foundation

/// 与 7c穿线网站 https://7cchuanxian.com 的接口对接。
/// 网站接口全部是 POST + JSON，失败时返回 {"error": "提示"}。
struct APIClient {
    static let shared = APIClient()
    let baseURL = URL(string: "https://7cchuanxian.com")!

    struct APIError: LocalizedError {
        var message: String
        var errorDescription: String? { message }
    }

    private struct ErrorBody: Codable { var error: String? }

    private func post<Body: Encodable>(_ path: String, body: Body) async throws -> Data {
        var request = URLRequest(url: baseURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("7cChuanXian-iOS/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 20
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw APIError(message: "网络异常，请稍后再试")
        }
        if http.statusCode != 200 {
            if let err = try? JSONDecoder().decode(ErrorBody.self, from: data),
               let message = err.error, !message.isEmpty {
                throw APIError(message: message)
            }
            throw APIError(message: "服务器返回 \(http.statusCode)，请稍后再试")
        }
        return data
    }

    private struct EmptyBody: Codable {}

    /// 拉取店铺设置 + 线单（只读）
    func fetchShop() async throws -> ShopResponse {
        let data = try await post("api/getshop", body: EmptyBody())
        return try JSONDecoder().decode(ShopResponse.self, from: data)
    }

    struct SubmitOrderBody: Codable {
        var name: String
        var contact: String
        var racket: String
        var stringLabel: String
        var priceCents: Int
        var mainT: Int
        var crossT: Int
        var quantity: Int
        var grommets: Bool
        var dropoff: String
        var note: String
    }

    private struct CodeResponse: Codable { var code: String }

    /// 提交订单，返回取拍码
    func submitOrder(_ body: SubmitOrderBody) async throws -> String {
        let data = try await post("api/submitorder", body: body)
        return try JSONDecoder().decode(CodeResponse.self, from: data).code
    }

    private struct CodeBody: Codable { var code: String }

    /// 凭取拍码查进度
    func lookupOrder(code: String) async throws -> OrderInfo {
        let data = try await post("api/lookuporder", body: CodeBody(code: code))
        return try JSONDecoder().decode(OrderInfo.self, from: data)
    }

    private struct MarkPaidBody: Codable {
        var code: String
        var method: String // "wechat" 或 "alipay"
    }

    private struct OKResponse: Codable {
        var ok: Bool?
        var payStatus: String?
    }

    /// 客户扫码付款后点「我已付款」，等店主确认到账
    func markPaid(code: String, method: String) async throws {
        _ = try await post("api/markpaid", body: MarkPaidBody(code: code, method: method))
    }

    private struct SendMessageBody: Codable {
        var name: String
        var contact: String
        var message: String
    }

    /// 给店主留言，返回留言码
    func sendMessage(name: String, contact: String, message: String) async throws -> String {
        let data = try await post(
            "api/sendmessage",
            body: SendMessageBody(name: name, contact: contact, message: message)
        )
        return try JSONDecoder().decode(CodeResponse.self, from: data).code
    }

    var wechatPayImageURL: URL { baseURL.appendingPathComponent("pay/wechat.jpg") }
    var alipayPayImageURL: URL { baseURL.appendingPathComponent("pay/alipay.jpg") }
}

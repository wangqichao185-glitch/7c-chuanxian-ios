import Foundation

// MARK: - 服务器返回的数据结构（字段与 https://7cchuanxian.com 接口一致）

struct ShopSettings: Codable {
    var shopName: String
    var ownerName: String
    var phone: String
    var wechat: String
    var address: String
    var hours: String
    var douyin: String
    var notice: String
    var ownStringFeeCents: Int
    var grommetFeeCents: Int
}

struct StringItem: Codable, Identifiable, Hashable {
    var id: Int
    var brand: String
    var name: String
    var priceCents: Int
    var description: String
    var active: Int

    var label: String { "\(brand) \(name)" }
    var isActive: Bool { active == 1 }
}

struct ShopResponse: Codable {
    var settings: ShopSettings
    var strings: [StringItem]
}

struct OrderInfo: Codable {
    var code: String
    var racket: String
    var stringLabel: String
    var priceCents: Int
    var mainT: Int
    var crossT: Int
    var quantity: Int
    var grommets: Bool
    var dropoff: String
    var status: String
    var created: Int
    var payStatus: String
    var payMethod: String

    var statusText: String {
        switch status {
        case "pending": return "待穿线"
        case "stringing": return "穿线中"
        case "done": return "可取拍"
        case "picked_up": return "已取走"
        case "cancelled": return "已取消"
        default: return status
        }
    }

    var payStatusText: String {
        switch payStatus {
        case "paid": return "已付款"
        case "pending_confirm": return "已付款 · 待店主确认"
        default: return "未付款"
        }
    }
}

// MARK: - 内置兜底数据（连不上服务器时用，价格与网站一致）

enum FallbackCatalog {
    static let settings = ShopSettings(
        shopName: "7c穿线",
        ownerName: "7c",
        phone: "19831936879",
        wechat: "19831936879",
        address: "邯郸职业技术学院",
        hours: "12~不定",
        douyin: "重生之我在邯职当穿线师（抖音号 58929158754）",
        notice: "邯职包取送 · 自带线因质量问题断伤概不负责 · 下单请备注好球拍、磅数、球线 · 裂拍、修复拍出现任何断裂问题概不负责",
        ownStringFeeCents: 2000,
        grommetFeeCents: 2000
    )

    static let strings: [StringItem] = [
        StringItem(id: 1, brand: "胜利", name: "VBS-66", priceCents: 4500, description: "", active: 1),
        StringItem(id: 2, brand: "胜利", name: "VBS-70", priceCents: 4300, description: "", active: 1),
        StringItem(id: 3, brand: "尤尼克斯", name: "BG-95", priceCents: 7000, description: "已停产款", active: 1),
        StringItem(id: 4, brand: "尤尼克斯", name: "BG-66um", priceCents: 6000, description: "", active: 1),
        StringItem(id: 5, brand: "尤尼克斯", name: "BG-80P", priceCents: 6500, description: "", active: 1),
        StringItem(id: 6, brand: "尤尼克斯", name: "BG-80", priceCents: 6000, description: "", active: 1),
        StringItem(id: 7, brand: "尤尼克斯", name: "BG-65 Titanium", priceCents: 5000, description: "", active: 1),
        StringItem(id: 8, brand: "尤尼克斯", name: "BG-65", priceCents: 4500, description: "耐打经典款", active: 1),
        StringItem(id: 9, brand: "尤尼克斯", name: "XB63", priceCents: 7000, description: "", active: 1),
        StringItem(id: 10, brand: "李宁", name: "一号线", priceCents: 5000, description: "", active: 1),
        StringItem(id: 11, brand: "李宁", name: "N65线", priceCents: 5000, description: "", active: 1),
        StringItem(id: 12, brand: "高神", name: "雷鸣65线", priceCents: 5000, description: "", active: 1),
        StringItem(id: 13, brand: "力远", name: "训练线", priceCents: 2500, description: "便宜耐打，适合训练", active: 1)
    ]

    /// 加急费（分/支），与网站一致
    static let rushFeeCents = 1000
}

// MARK: - 金额格式

func yuanText(_ cents: Int) -> String {
    if cents % 100 == 0 {
        return "¥\(cents / 100)"
    }
    return String(format: "¥%.2f", Double(cents) / 100.0)
}

import Foundation

/// 全 App 共享状态：店铺信息、线单、当前选线（选线助手和下单页共用同一份，避免带入时对不上）。
@MainActor
final class ShopStore: ObservableObject {
    @Published var settings: ShopSettings = FallbackCatalog.settings
    @Published var strings: [StringItem] = FallbackCatalog.strings
    /// true = 没连上服务器，正在用内置线单兜底
    @Published var isOfflineFallback = false
    @Published var isLoading = false

    @Published var selectedTab = 0
    /// 当前选的线：nil = 还没选，-1 = 自带线，其余为线单 id
    @Published var selectedStringID: Int? = nil
    @Published var mainTension = 26

    var activeStrings: [StringItem] { strings.filter { $0.isActive } }

    var selectedItem: StringItem? {
        guard let id = selectedStringID, id > 0 else { return nil }
        return activeStrings.first { $0.id == id }
    }

    var isOwnStringSelected: Bool { selectedStringID == -1 }

    /// 选中球线的单价（分），没选返回 nil
    var selectedPriceCents: Int? {
        if isOwnStringSelected { return settings.ownStringFeeCents }
        return selectedItem?.priceCents
    }

    /// 提交订单时写进 stringLabel 的文字，与网站一致
    var selectedLabel: String {
        if isOwnStringSelected { return "自带线（手工）" }
        return selectedItem?.label ?? ""
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let shop = try await APIClient.shared.fetchShop()
            settings = shop.settings
            if !shop.strings.isEmpty {
                strings = shop.strings
            }
            isOfflineFallback = false
        } catch {
            // 连不上就用内置线单，界面上会提示
            isOfflineFallback = true
        }
    }

    /// 按品牌+型号找线（选线助手推荐用），找不到返回 nil
    func findString(brand: String, name: String) -> StringItem? {
        activeStrings.first { $0.brand == brand && $0.name == name }
    }
}

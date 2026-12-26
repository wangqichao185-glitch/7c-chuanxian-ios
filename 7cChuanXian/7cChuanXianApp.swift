import SwiftUI

@main
struct ChuanXianApp: App {
    @StateObject private var store = ShopStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .task { await store.load() }
        }
    }
}

struct ContentView: View {
    @EnvironmentObject private var store: ShopStore

    var body: some View {
        TabView(selection: $store.selectedTab) {
            HomeView()
                .tabItem { Label("首页", systemImage: "house.fill") }
                .tag(0)
            OrderView()
                .tabItem { Label("下单", systemImage: "cart.fill") }
                .tag(1)
            AssistantView()
                .tabItem { Label("选线助手", systemImage: "wand.and.stars") }
                .tag(2)
            RecordsView()
                .tabItem { Label("我的记录", systemImage: "list.bullet.rectangle.fill") }
                .tag(3)
        }
        .tint(Color(red: 0.04, green: 0.42, blue: 0.28))
    }
}

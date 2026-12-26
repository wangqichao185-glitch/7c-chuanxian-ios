import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var store: ShopStore
    @State private var copiedWechat = false
    @State private var showMessageSheet = false

    var body: some View {
        NavigationStack {
            List {
                headerSection
                if store.isOfflineFallback {
                    Section {
                        Label("暂时连不上服务器，线价为内置价格，下单前请确认网络", systemImage: "wifi.slash")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                contactSection
                priceSection
                noticeSection
            }
            .navigationTitle(store.settings.shopName)
            .refreshable { await store.load() }
            .sheet(isPresented: $showMessageSheet) {
                MessageSheet()
            }
        }
    }

    private var headerSection: some View {
        Section {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Image(systemName: "figure.badminton")
                        .font(.system(size: 34))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(store.settings.shopName)
                            .font(.title2.bold())
                        Text("羽毛球拍穿线 · 邯职包取送")
                            .font(.subheadline)
                            .opacity(0.9)
                    }
                }
                Label(store.settings.address, systemImage: "mappin.and.ellipse")
                    .font(.subheadline)
                Label("营业时间 \(store.settings.hours)", systemImage: "clock")
                    .font(.subheadline)
                if !store.settings.douyin.isEmpty {
                    Label(store.settings.douyin, systemImage: "play.rectangle.fill")
                        .font(.caption)
                        .opacity(0.9)
                }
            }
            .foregroundStyle(.white)
            .padding(.vertical, 8)
            .listRowBackground(
                LinearGradient(
                    colors: [brandDarkGreen, brandGreen],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
        }
    }

    private var contactSection: some View {
        Section("联系店主") {
            if let phoneURL = URL(string: "tel://\(store.settings.phone)") {
                Link(destination: phoneURL) {
                    Label("一键拨号 \(store.settings.phone)", systemImage: "phone.fill")
                }
            }
            Button {
                copyToPasteboard(store.settings.wechat)
                copiedWechat = true
            } label: {
                Label(
                    copiedWechat ? "微信号已复制，去微信粘贴添加" : "复制微信号 \(store.settings.wechat)",
                    systemImage: copiedWechat ? "checkmark.circle.fill" : "doc.on.doc.fill"
                )
            }
            Button {
                showMessageSheet = true
            } label: {
                Label("给店主留言", systemImage: "envelope.fill")
            }
            Button {
                store.selectedTab = 1
            } label: {
                Label("立即下单穿线", systemImage: "cart.fill")
                    .font(.headline)
            }
        }
    }

    private var priceSection: some View {
        Section("线价一览（包手工，点一款直接去下单）") {
            priceRow(
                title: "自带线（只收手工）",
                subtitle: "自带线质量问题断伤概不负责",
                priceCents: store.settings.ownStringFeeCents
            ) {
                store.selectedStringID = -1
                store.selectedTab = 1
            }
            ForEach(store.activeStrings) { item in
                priceRow(
                    title: item.label,
                    subtitle: item.description,
                    priceCents: item.priceCents
                ) {
                    store.selectedStringID = item.id
                    store.selectedTab = 1
                }
            }
            HStack {
                Text("护线管（李宁原装，一套包手工）")
                Spacer()
                Text(yuanText(store.settings.grommetFeeCents))
                    .foregroundStyle(.secondary)
            }
            HStack {
                Text("加急（每支）")
                Spacer()
                Text(yuanText(FallbackCatalog.rushFeeCents))
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func priceRow(title: String, subtitle: String, priceCents: Int, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                    if !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(yuanText(priceCents))
                    .font(.headline)
                    .foregroundStyle(brandGreen)
                Image(systemName: "chevron.right")
                    .font(.caption)
                    .foregroundStyle(.tertiary)
            }
        }
    }

    private var noticeSection: some View {
        Section("须知") {
            Text(store.settings.notice)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// 给店主留言（走网站 /api/sendmessage）
struct MessageSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("customerName") private var savedName = ""
    @AppStorage("customerContact") private var savedContact = ""

    @State private var name = ""
    @State private var contact = ""
    @State private var message = ""
    @State private var isSending = false
    @State private var resultText: String? = nil
    @State private var errorText: String? = nil

    var body: some View {
        NavigationStack {
            Form {
                Section("你的信息") {
                    TextField("姓名", text: $name)
                    TextField("手机号 / 微信", text: $contact)
                        .keyboardType(.phonePad)
                }
                Section("留言内容") {
                    TextField("想问店主什么？", text: $message, axis: .vertical)
                        .lineLimit(3...6)
                }
                if let resultText {
                    Section {
                        Label(resultText, systemImage: "checkmark.circle.fill")
                            .foregroundStyle(brandGreen)
                    }
                }
                if let errorText {
                    Section {
                        Text(errorText)
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    Button {
                        send()
                    } label: {
                        if isSending {
                            ProgressView()
                        } else {
                            Text("发送留言")
                                .frame(maxWidth: .infinity)
                        }
                    }
                    .disabled(isSending)
                }
            }
            .navigationTitle("给店主留言")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
            .onAppear {
                if name.isEmpty { name = savedName }
                if contact.isEmpty { contact = savedContact }
            }
        }
    }

    private func send() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedContact = contact.trimmingCharacters(in: .whitespaces)
        let trimmedMessage = message.trimmingCharacters(in: .whitespaces)
        guard !trimmedName.isEmpty, !trimmedContact.isEmpty else {
            errorText = "请填姓名和手机号/微信"
            return
        }
        guard !trimmedMessage.isEmpty else {
            errorText = "请写留言内容"
            return
        }
        isSending = true
        errorText = nil
        Task {
            do {
                let code = try await APIClient.shared.sendMessage(
                    name: trimmedName,
                    contact: trimmedContact,
                    message: trimmedMessage
                )
                savedName = trimmedName
                savedContact = trimmedContact
                resultText = "留言已发送，留言码 \(code)，店主会尽快回复"
                message = ""
            } catch {
                errorText = error.localizedDescription
            }
            isSending = false
        }
    }
}

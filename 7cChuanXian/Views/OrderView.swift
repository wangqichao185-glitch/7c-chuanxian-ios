import SwiftUI

struct OrderView: View {
    @EnvironmentObject private var store: ShopStore

    @AppStorage("customerName") private var savedName = ""
    @AppStorage("customerContact") private var savedContact = ""
    @AppStorage("lastPickupCode") private var lastPickupCode = ""

    @State private var autoCross = true
    @State private var crossTension = 28
    @State private var quantity = 1
    @State private var withGrommets = false
    @State private var rush = false

    @State private var name = ""
    @State private var contact = ""
    @State private var racket = ""
    @State private var dropoff = ""
    @State private var note = ""

    @State private var isSubmitting = false
    @State private var submitError: String? = nil
    @State private var submittedCode: String? = nil
    @State private var submittedAmountCents = 0

    @State private var lookupCode = ""
    @State private var isLookingUp = false
    @State private var lookupError: String? = nil
    @State private var lookedUpOrder: OrderInfo? = nil

    private var effectiveCross: Int { autoCross ? store.mainTension + 2 : crossTension }

    private var totalCents: Int {
        guard let unit = store.selectedPriceCents else { return 0 }
        var total = unit * quantity
        if withGrommets { total += store.settings.grommetFeeCents * quantity }
        if rush { total += FallbackCatalog.rushFeeCents * quantity }
        return total
    }

    var body: some View {
        NavigationStack {
            List {
                if store.isOfflineFallback {
                    Section {
                        Label("暂时连不上服务器，显示的是内置线价；提交订单需要网络", systemImage: "wifi.slash")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }
                }
                stringSection
                tensionSection
                optionsSection
                customerSection
                submitSection
                lookupSection
            }
            .navigationTitle("下单穿线")
            .onAppear {
                if name.isEmpty { name = savedName }
                if contact.isEmpty { contact = savedContact }
                if lookupCode.isEmpty { lookupCode = lastPickupCode }
            }
            .sheet(item: submittedCodeBinding) { wrapper in
                OrderSuccessSheet(code: wrapper.code, amountCents: submittedAmountCents) {
                    lookupCode = wrapper.code
                    lookup()
                }
            }
        }
    }

    // sheet(item:) 需要 Identifiable，这里包一层
    private struct CodeWrapper: Identifiable {
        var code: String
        var id: String { code }
    }

    private var submittedCodeBinding: Binding<CodeWrapper?> {
        Binding(
            get: { submittedCode.map { CodeWrapper(code: $0) } },
            set: { submittedCode = $0?.code }
        )
    }

    // MARK: - 选线

    private var stringSection: some View {
        Section("选球线（包手工）") {
            stringRow(
                title: "自带线（只收手工）",
                subtitle: "自带线质量问题断伤概不负责",
                priceCents: store.settings.ownStringFeeCents,
                isSelected: store.isOwnStringSelected
            ) {
                store.selectedStringID = -1
            }
            ForEach(store.activeStrings) { item in
                stringRow(
                    title: item.label,
                    subtitle: item.description,
                    priceCents: item.priceCents,
                    isSelected: store.selectedStringID == item.id
                ) {
                    store.selectedStringID = item.id
                }
            }
        }
    }

    private func stringRow(title: String, subtitle: String, priceCents: Int, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: isSelected ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(isSelected ? brandGreen : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundStyle(.primary)
                        .fontWeight(isSelected ? .bold : .regular)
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
            }
        }
    }

    // MARK: - 磅数与选项

    private var tensionSection: some View {
        Section("磅数") {
            Stepper(value: $store.mainTension, in: 18...32) {
                HStack {
                    Text("竖磅")
                    Spacer()
                    Text("\(store.mainTension) 磅")
                        .font(.headline)
                }
            }
            Toggle("横磅自动 = 竖磅 + 2", isOn: $autoCross)
            if autoCross {
                HStack {
                    Text("横磅")
                    Spacer()
                    Text("\(effectiveCross) 磅")
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            } else {
                Stepper(value: $crossTension, in: 18...34) {
                    HStack {
                        Text("横磅")
                        Spacer()
                        Text("\(crossTension) 磅")
                            .font(.headline)
                    }
                }
            }
            Text("拿不准磅数？去「选线助手」看看推荐")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var optionsSection: some View {
        Section("数量与附加") {
            Stepper(value: $quantity, in: 1...20) {
                HStack {
                    Text("球拍数量")
                    Spacer()
                    Text("\(quantity) 支")
                        .font(.headline)
                }
            }
            Toggle(isOn: $withGrommets) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("换护线管（李宁原装）")
                    Text("每支 \(yuanText(store.settings.grommetFeeCents))，一套包手工")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $rush) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("加急")
                    Text("每支 \(yuanText(FallbackCatalog.rushFeeCents))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var customerSection: some View {
        Section("你的信息") {
            TextField("姓名（必填）", text: $name)
            TextField("手机号 / 微信（必填）", text: $contact)
                .keyboardType(.phonePad)
            TextField("球拍型号，如：黑龙牙 TD", text: $racket)
            TextField("送拍时间，如：明天下午", text: $dropoff)
            TextField("备注（选填）", text: $note, axis: .vertical)
                .lineLimit(1...3)
        }
    }

    private var submitSection: some View {
        Section {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("应付总额")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.selectedStringID == nil ? "先选球线" : "\(store.selectedLabel) × \(quantity)\(withGrommets ? " + 护线管" : "")\(rush ? " + 加急" : "")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text(yuanText(totalCents))
                    .font(.title2.bold())
                    .foregroundStyle(brandGreen)
            }
            if let submitError {
                Text(submitError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button {
                submit()
            } label: {
                if isSubmitting {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                } else {
                    Text("提交订单")
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(brandGreen)
            .disabled(isSubmitting)
            Text("提交后会生成取拍码，凭码查进度、取拍。邯职包取送，也可送到\(store.settings.address)。")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func submit() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let trimmedContact = contact.trimmingCharacters(in: .whitespaces)
        guard store.selectedStringID != nil else {
            submitError = "先选择球线"
            return
        }
        guard !trimmedName.isEmpty, !trimmedContact.isEmpty else {
            submitError = "请填姓名和手机号/微信"
            return
        }
        submitError = nil
        isSubmitting = true

        let finalNote = note + (rush ? " 【加急】" : "")
        let body = APIClient.SubmitOrderBody(
            name: trimmedName,
            contact: trimmedContact,
            racket: racket.trimmingCharacters(in: .whitespaces),
            stringLabel: store.selectedLabel,
            priceCents: totalCents,
            mainT: store.mainTension,
            crossT: effectiveCross,
            quantity: quantity,
            grommets: withGrommets,
            dropoff: dropoff.trimmingCharacters(in: .whitespaces),
            note: finalNote.trimmingCharacters(in: .whitespaces)
        )
        let amount = totalCents

        Task {
            do {
                let code = try await APIClient.shared.submitOrder(body)
                savedName = trimmedName
                savedContact = trimmedContact
                lastPickupCode = code
                submittedAmountCents = amount
                submittedCode = code
            } catch {
                submitError = error.localizedDescription
            }
            isSubmitting = false
        }
    }

    // MARK: - 查进度

    private var lookupSection: some View {
        Section("凭取拍码查进度") {
            HStack {
                TextField("取拍码，如 CX 开头", text: $lookupCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                Button {
                    lookup()
                } label: {
                    if isLookingUp {
                        ProgressView()
                    } else {
                        Text("查询")
                            .fontWeight(.bold)
                    }
                }
                .disabled(isLookingUp)
            }
            if let lookupError {
                Text(lookupError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let order = lookedUpOrder {
                VStack(alignment: .leading, spacing: 12) {
                    StatusStepsView(status: order.status)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("状态：\(order.statusText) · \(order.payStatusText)")
                            .font(.subheadline.bold())
                        Text("球线：\(order.stringLabel)")
                        Text("磅数：竖 \(order.mainT) / 横 \(order.crossT) 磅")
                        Text("球拍：\(order.racket.isEmpty ? "-" : order.racket) × \(order.quantity)\(order.grommets ? " · 含护线管" : "")")
                        if !order.dropoff.isEmpty {
                            Text("送拍：\(order.dropoff)")
                        }
                        Text("金额：\(yuanText(order.priceCents))")
                    }
                    .font(.subheadline)
                    if order.status != "cancelled" {
                        Divider()
                        PayView(
                            code: order.code,
                            amountCents: order.priceCents,
                            payStatus: order.payStatus,
                            payMethod: order.payMethod,
                            onMarkedPaid: { lookup() }
                        )
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func lookup() {
        let code = lookupCode.trimmingCharacters(in: .whitespaces).uppercased()
        guard !code.isEmpty else {
            lookupError = "请填取拍码"
            return
        }
        lookupCode = code
        lookupError = nil
        isLookingUp = true
        Task {
            do {
                lookedUpOrder = try await APIClient.shared.lookupOrder(code: code)
                lastPickupCode = code
            } catch {
                lookedUpOrder = nil
                lookupError = error.localizedDescription
            }
            isLookingUp = false
        }
    }
}

/// 下单成功页：取拍码 + 收款码
struct OrderSuccessSheet: View {
    var code: String
    var amountCents: Int
    var onCheckProgress: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var copied = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 52))
                            .foregroundStyle(brandGreen)
                        Text("下单成功")
                            .font(.title2.bold())
                        Text("你的取拍码")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(code)
                            .font(.system(size: 30, weight: .bold, design: .monospaced))
                            .textSelection(.enabled)
                        Button {
                            copyToPasteboard(code)
                            copied = true
                        } label: {
                            Label(copied ? "已复制" : "复制取拍码", systemImage: "doc.on.doc")
                        }
                        Text("凭取拍码查进度和取拍，请保存好。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                }
                Section("付款") {
                    PayView(code: code, amountCents: amountCents, payStatus: "unpaid", payMethod: "")
                }
                Section {
                    Button("查看订单进度") {
                        dismiss()
                        onCheckProgress()
                    }
                    .font(.headline)
                }
            }
            .navigationTitle("订单已提交")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                }
            }
        }
    }
}

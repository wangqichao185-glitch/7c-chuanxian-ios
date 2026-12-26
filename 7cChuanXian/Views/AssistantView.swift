import SwiftUI

/// 选线助手：按水平 / 打法 / 预算 / 手臂酸痛推荐球线和磅数，一键带入下单页。
struct AssistantView: View {
    @EnvironmentObject private var store: ShopStore

    enum Level: String, CaseIterable, Identifiable {
        case beginner = "新手"
        case intermediate = "进阶"
        case advanced = "高手"
        var id: String { rawValue }
    }

    enum Style: String, CaseIterable, Identifiable {
        case attack = "进攻"
        case balanced = "均衡"
        case control = "防守控制"
        var id: String { rawValue }
    }

    enum Budget: String, CaseIterable, Identifiable {
        case low = "30元内"
        case mid = "50元内"
        case high = "不限"
        var id: String { rawValue }
        var capCents: Int {
            switch self {
            case .low: return 3000
            case .mid: return 5000
            case .high: return Int.max
            }
        }
    }

    @State private var level: Level = .intermediate
    @State private var style: Style = .balanced
    @State private var budget: Budget = .mid
    @State private var armPain = false
    @State private var recommendation: Recommendation? = nil

    struct Recommendation {
        var item: StringItem
        var tensionLow: Int
        var tensionHigh: Int
        var reason: String
        var tensionMid: Int { (tensionLow + tensionHigh) / 2 }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("你的水平") {
                    Picker("水平", selection: $level) {
                        ForEach(Level.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("你的打法") {
                    Picker("打法", selection: $style) {
                        ForEach(Style.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section("预算（包手工）") {
                    Picker("预算", selection: $budget) {
                        ForEach(Budget.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                }
                Section {
                    Toggle("手臂容易酸痛", isOn: $armPain)
                    Text("手臂容易酸的话，会优先推荐偏软的线并把磅数放低一点。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Section {
                    Button {
                        recommendation = recommend()
                    } label: {
                        Text("给我推荐")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(brandGreen)
                }

                if let rec = recommendation {
                    Section("推荐结果") {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(rec.item.label)
                                        .font(.title3.bold())
                                    if !rec.item.description.isEmpty {
                                        Text(rec.item.description)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                Spacer()
                                Text(yuanText(rec.item.priceCents))
                                    .font(.title3.bold())
                                    .foregroundStyle(brandGreen)
                            }
                            Label("建议竖磅 \(rec.tensionLow)–\(rec.tensionHigh) 磅（横磅自动 +2）", systemImage: "gauge.with.needle")
                                .font(.subheadline)
                            Text(rec.reason)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)

                        Button {
                            // 推荐线和建议磅数一起写入共享状态，再切到下单页，保证带入的一致
                            store.selectedStringID = rec.item.id
                            store.mainTension = rec.tensionMid
                            store.selectedTab = 1
                        } label: {
                            Text("一键带入下单（竖磅 \(rec.tensionMid)）")
                                .font(.headline)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(brandGreen)
                    }
                }

                Section("小提示") {
                    Text("磅数不是越高越好：磅数高控制和爆发更好，但甜区变小、手臂负担更大；磅数低弹性好、更省力。拿不准先从推荐范围的中间值试起。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("选线助手")
        }
    }

    // MARK: - 推荐逻辑

    private func recommend() -> Recommendation? {
        // 先按预算筛，再按场景挑；挑中的线必须在当前线单里真实存在
        let pool = store.activeStrings.filter { $0.priceCents <= budget.capCents }
        guard !pool.isEmpty else { return nil }

        func pick(_ candidates: [(brand: String, name: String)]) -> StringItem? {
            for candidate in candidates {
                if let item = pool.first(where: { $0.brand == candidate.brand && $0.name == candidate.name }) {
                    return item
                }
            }
            return nil
        }

        let item: StringItem
        let reason: String
        var low: Int
        var high: Int

        if armPain {
            item = pick([("尤尼克斯", "BG-65"), ("胜利", "VBS-70"), ("力远", "训练线")]) ?? pool[0]
            reason = "手臂容易酸，优先耐打偏软的线，磅数放低，击球更省力、震感更小。先把手臂养好再慢慢加磅。"
            low = 22; high = 24
        } else if level == .beginner {
            item = pick([("力远", "训练线"), ("胜利", "VBS-70"), ("尤尼克斯", "BG-65")]) ?? pool[0]
            reason = "新手阶段先求耐打和好上手，便宜耐用的线练基本功最划算，低磅弹性好、更容易借力。"
            low = 22; high = 24
        } else if style == .attack {
            item = pick([("尤尼克斯", "BG-80P"), ("尤尼克斯", "XB63"), ("尤尼克斯", "BG-66um"), ("李宁", "一号线"), ("胜利", "VBS-66")]) ?? pool[0]
            reason = "进攻打法要爆发和下压感，这款线弹性足、杀球干脆；磅数偏高一点，落点更准。"
            low = level == .advanced ? 27 : 25
            high = level == .advanced ? 29 : 27
        } else if style == .control {
            item = pick([("尤尼克斯", "BG-66um"), ("李宁", "N65线"), ("尤尼克斯", "BG-80"), ("高神", "雷鸣65线"), ("胜利", "VBS-66")]) ?? pool[0]
            reason = "防守控制打法讲究手感和落点，这款线控球细腻，吊球、挡网更稳。"
            low = level == .advanced ? 26 : 24
            high = level == .advanced ? 28 : 26
        } else {
            item = pick([("尤尼克斯", "BG-80"), ("李宁", "一号线"), ("胜利", "VBS-66"), ("尤尼克斯", "BG-65 Titanium"), ("尤尼克斯", "BG-65")]) ?? pool[0]
            reason = "均衡打法选攻守兼备的线最稳妥，进攻不软、防守不飘，适合大多数球友。"
            low = level == .advanced ? 26 : 24
            high = level == .advanced ? 28 : 26
        }

        if budget == .low {
            // 30 元内只有训练线，理由里说明
            return Recommendation(
                item: item,
                tensionLow: low,
                tensionHigh: high,
                reason: "预算 30 元内首选这款，便宜耐打，日常训练完全够用。" + reason
            )
        }
        return Recommendation(item: item, tensionLow: low, tensionHigh: high, reason: reason)
    }
}

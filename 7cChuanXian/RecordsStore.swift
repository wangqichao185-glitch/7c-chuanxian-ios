import Foundation

/// 一条本地穿线记录（只存在手机里，不上传服务器）
struct StringingRecord: Codable, Identifiable {
    var id: UUID = UUID()
    var racket: String
    var stringName: String
    var mainTension: Int
    var crossTension: Int
    var date: Date
    /// 每周打几次
    var timesPerWeek: Int

    var daysSince: Int {
        let start = Calendar.current.startOfDay(for: date)
        let today = Calendar.current.startOfDay(for: Date())
        return max(0, Calendar.current.dateComponents([.day], from: start, to: today).day ?? 0)
    }

    /// 估算已经打了多少小时：每周次数 × 每次约 2 小时 × 周数
    var estimatedHours: Double {
        Double(timesPerWeek) * 2.0 * Double(daysSince) / 7.0
    }

    enum ReminderState {
        case ok
        case soon
        case overdue

        var text: String {
            switch self {
            case .ok: return "状态正常"
            case .soon: return "快到换线时间了"
            case .overdue: return "该换线了"
            }
        }
    }

    /// 换线提醒：累计约 40 小时或满 90 天，先到为准；接近时提前提醒
    var reminderState: ReminderState {
        if estimatedHours >= 40 || daysSince >= 90 {
            return .overdue
        }
        if estimatedHours >= 30 || daysSince >= 70 {
            return .soon
        }
        return .ok
    }
}

/// 本地记录存取：Codable + Documents 目录 JSON 文件
@MainActor
final class RecordsStore: ObservableObject {
    @Published var records: [StringingRecord] = []

    private var fileURL: URL {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("stringing-records.json")
    }

    init() {
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([StringingRecord].self, from: data) else {
            records = []
            return
        }
        records = decoded.sorted { $0.date > $1.date }
    }

    func add(_ record: StringingRecord) {
        records.insert(record, at: 0)
        records.sort { $0.date > $1.date }
        save()
    }

    func delete(at offsets: IndexSet) {
        records.remove(atOffsets: offsets)
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(records) {
            try? data.write(to: fileURL, options: [.atomic])
        }
    }
}

import SwiftUI

struct RecordsView: View {
    @EnvironmentObject private var store: ShopStore
    @StateObject private var recordsStore = RecordsStore()
    @State private var showAddSheet = false

    var body: some View {
        NavigationStack {
            List {
                if recordsStore.records.isEmpty {
                    Section {
                        VStack(spacing: 10) {
                            Image(systemName: "list.bullet.rectangle")
                                .font(.system(size: 40))
                                .foregroundStyle(.secondary)
                            Text("还没有穿线记录")
                                .font(.headline)
                            Text("每次穿完线记一条，App 会按你打球的频率提醒你什么时候该换线。记录只存在你的手机里。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                    }
                } else {
                    ForEach(recordsStore.records) { record in
                        recordRow(record)
                    }
                    .onDelete { offsets in
                        recordsStore.delete(at: offsets)
                    }
                }
            }
            .navigationTitle("我的记录")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddSheet = true
                    } label: {
                        Label("添加记录", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $showAddSheet) {
                AddRecordSheet(recordsStore: recordsStore)
                    .environmentObject(store)
            }
        }
    }

    private func recordRow(_ record: StringingRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(record.racket.isEmpty ? "我的球拍" : record.racket)
                    .font(.headline)
                Spacer()
                reminderBadge(record.reminderState)
            }
            Text("\(record.stringName) · 竖 \(record.mainTension) / 横 \(record.crossTension) 磅")
                .font(.subheadline)
            HStack(spacing: 12) {
                Label(record.date.formatted(date: .abbreviated, time: .omitted), systemImage: "calendar")
                Label("已穿 \(record.daysSince) 天", systemImage: "clock")
                Label("每周 \(record.timesPerWeek) 次", systemImage: "figure.badminton")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            if record.reminderState != .ok {
                Button("去下单换线") {
                    store.selectedTab = 1
                }
                .font(.caption.bold())
                .foregroundStyle(brandGreen)
            }
        }
        .padding(.vertical, 4)
    }

    private func reminderBadge(_ state: StringingRecord.ReminderState) -> some View {
        let color: Color = state == .overdue ? .red : (state == .soon ? .orange : brandGreen)
        return Text(state.text)
            .font(.caption.bold())
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(color.opacity(0.15))
            .foregroundStyle(color)
            .clipShape(Capsule())
    }
}

struct AddRecordSheet: View {
    @EnvironmentObject private var store: ShopStore
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var recordsStore: RecordsStore

    @State private var racket = ""
    @State private var stringName = ""
    @State private var mainTension = 26
    @State private var date = Date()
    @State private var timesPerWeek = 2

    var body: some View {
        NavigationStack {
            Form {
                Section("球拍与球线") {
                    TextField("球拍型号，如：黑龙牙 TD", text: $racket)
                    Picker("球线", selection: $stringName) {
                        Text("请选择").tag("")
                        Text("自带线").tag("自带线")
                        ForEach(store.activeStrings) { item in
                            Text(item.label).tag(item.label)
                        }
                    }
                    Stepper(value: $mainTension, in: 18...32) {
                        HStack {
                            Text("竖磅")
                            Spacer()
                            Text("\(mainTension) 磅（横磅 \(mainTension + 2)）")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                Section("时间与频率") {
                    DatePicker("穿线日期", selection: $date, in: ...Date(), displayedComponents: .date)
                    Stepper(value: $timesPerWeek, in: 1...7) {
                        HStack {
                            Text("每周打几次")
                            Spacer()
                            Text("\(timesPerWeek) 次")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("App 按累计约 40 小时或满 90 天提醒换线，接近时提前提醒。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("添加穿线记录")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        recordsStore.add(
                            StringingRecord(
                                racket: racket.trimmingCharacters(in: .whitespaces),
                                stringName: stringName.isEmpty ? "未填写" : stringName,
                                mainTension: mainTension,
                                crossTension: mainTension + 2,
                                date: date,
                                timesPerWeek: timesPerWeek
                            )
                        )
                        dismiss()
                    }
                }
            }
        }
    }
}

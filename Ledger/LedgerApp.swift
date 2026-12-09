import SwiftUI

@main
struct LedgerApp: App {
    var body: some Scene {
        WindowGroup { ContentView() }
    }
}

// MARK: - 数据

struct Entry: Codable, Identifiable {
    var id = UUID()
    var amount: Double          // 正数
    var isIncome: Bool
    var category: String
    var note: String
    var date: Date
}

struct Category: Identifiable {
    let name: String
    let icon: String
    let color: Color
    var id: String { name }
}

let expenseCategories: [Category] = [
    Category(name: "餐饮", icon: "fork.knife", color: Color(red: 0.85, green: 0.45, blue: 0.30)),
    Category(name: "交通", icon: "bus", color: Color(red: 0.30, green: 0.55, blue: 0.80)),
    Category(name: "购物", icon: "bag", color: Color(red: 0.80, green: 0.40, blue: 0.60)),
    Category(name: "学习", icon: "book", color: Color(red: 0.35, green: 0.65, blue: 0.45)),
    Category(name: "娱乐", icon: "gamecontroller", color: Color(red: 0.60, green: 0.45, blue: 0.85)),
    Category(name: "话费网费", icon: "wifi", color: Color(red: 0.25, green: 0.65, blue: 0.70)),
    Category(name: "日用", icon: "cart", color: Color(red: 0.75, green: 0.60, blue: 0.30)),
    Category(name: "其他", icon: "ellipsis.circle", color: Color(red: 0.55, green: 0.55, blue: 0.55)),
]

let incomeCategories: [Category] = [
    Category(name: "生活费", icon: "banknote", color: Color(red: 0.30, green: 0.70, blue: 0.40)),
    Category(name: "兼职", icon: "briefcase", color: Color(red: 0.30, green: 0.60, blue: 0.75)),
    Category(name: "红包", icon: "gift", color: Color(red: 0.85, green: 0.35, blue: 0.35)),
    Category(name: "其他收入", icon: "plus.circle", color: Color(red: 0.55, green: 0.55, blue: 0.55)),
]

func categoryNamed(_ name: String) -> Category {
    (expenseCategories + incomeCategories).first { $0.name == name }
        ?? Category(name: name, icon: "tag", color: .gray)
}

@MainActor
final class LedgerStore: ObservableObject {
    @Published var entries: [Entry] = [] { didSet { save() } }
    @AppStorage("monthlyBudget") var monthlyBudget: Double = 1500

    init() {
        if let data = UserDefaults.standard.data(forKey: "entries"),
           let decoded = try? JSONDecoder().decode([Entry].self, from: data) {
            entries = decoded
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(entries) {
            UserDefaults.standard.set(data, forKey: "entries")
        }
    }

    func add(_ entry: Entry) { entries.append(entry) }
    func delete(_ entry: Entry) { entries.removeAll { $0.id == entry.id } }

    func entries(inMonthOf date: Date) -> [Entry] {
        let cal = Calendar.current
        return entries.filter {
            cal.isDate($0.date, equalTo: date, toGranularity: .month)
        }
    }
}

// MARK: - 主界面

struct ContentView: View {
    @StateObject private var store = LedgerStore()
    @State private var tab = 0

    var body: some View {
        TabView(selection: $tab) {
            HomeView()
                .tabItem { Label("账本", systemImage: "list.bullet.rectangle") }
                .tag(0)
            StatsView()
                .tabItem { Label("统计", systemImage: "chart.pie") }
                .tag(1)
        }
        .environmentObject(store)
        .tint(Color(red: 0.16, green: 0.55, blue: 0.38))
    }
}

func money(_ v: Double) -> String {
    let f = NumberFormatter()
    f.numberStyle = .decimal
    f.minimumFractionDigits = v.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 2
    f.maximumFractionDigits = 2
    return f.string(from: NSNumber(value: v)) ?? "\(v)"
}

struct HomeView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var showAdd = false
    @State private var monthOffset = 0

    private var shownMonth: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }

    var body: some View {
        let monthEntries = store.entries(inMonthOf: shownMonth)
            .sorted { $0.date > $1.date }
        let expense = monthEntries.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount }
        let income = monthEntries.filter { $0.isIncome }.reduce(0) { $0 + $1.amount }

        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Button { monthOffset -= 1 } label: {
                                Image(systemName: "chevron.left")
                                    .frame(width: 44, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            Spacer()
                            Text(monthTitle(shownMonth)).font(.headline)
                            Spacer()
                            Button { monthOffset += 1 } label: {
                                Image(systemName: "chevron.right")
                                    .frame(width: 44, height: 36)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .disabled(monthOffset >= 0)
                        }
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("支出").font(.caption).foregroundStyle(.secondary)
                                Text("¥\(money(expense))")
                                    .font(.system(size: 30, weight: .heavy))
                            }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("收入").font(.caption).foregroundStyle(.secondary)
                                Text("¥\(money(income))")
                                    .font(.title3.weight(.bold))
                                    .foregroundStyle(Color(red: 0.16, green: 0.55, blue: 0.38))
                                Text("结余 ¥\(money(income - expense))")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        if store.monthlyBudget > 0 {
                            let ratio = expense / store.monthlyBudget
                            VStack(alignment: .leading, spacing: 4) {
                                ProgressView(value: min(ratio, 1))
                                    .tint(ratio > 1 ? .red : ratio > 0.8 ? .orange
                                          : Color(red: 0.16, green: 0.55, blue: 0.38))
                                Text("预算 ¥\(money(store.monthlyBudget)) · 已用 \(Int(ratio * 100))%")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                    .padding(.vertical, 6)
                }

                if monthEntries.isEmpty {
                    Section {
                        Text("这个月还没有账，点右上角记一笔")
                            .foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(groupedByDay(monthEntries), id: \.day) { group in
                        Section(dayTitle(group.day)) {
                            ForEach(group.items) { entry in
                                EntryRow(entry: entry)
                            }
                            .onDelete { offsets in
                                for i in offsets { store.delete(group.items[i]) }
                            }
                        }
                    }
                }
            }
            .navigationTitle("记账")
            .toolbar {
                Button { showAdd = true } label: {
                    Image(systemName: "plus.circle.fill").font(.title2)
                }
            }
            .sheet(isPresented: $showAdd) { AddEntryView() }
        }
    }

    private func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: date)
    }

    private func dayTitle(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "今天" }
        if cal.isDateInYesterday(date) { return "昨天" }
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "M月d日 EEEE"
        return f.string(from: date)
    }

    private func groupedByDay(_ entries: [Entry]) -> [(day: Date, items: [Entry])] {
        let cal = Calendar.current
        let groups = Dictionary(grouping: entries) { cal.startOfDay(for: $0.date) }
        return groups.keys.sorted(by: >).map { (day: $0, items: groups[$0] ?? []) }
    }
}

struct EntryRow: View {
    let entry: Entry
    var body: some View {
        let cat = categoryNamed(entry.category)
        HStack(spacing: 12) {
            Image(systemName: cat.icon)
                .foregroundStyle(.white)
                .frame(width: 36, height: 36)
                .background(cat.color, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.category).font(.body.weight(.semibold))
                if !entry.note.isEmpty {
                    Text(entry.note).font(.caption).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Text("\(entry.isIncome ? "+" : "-")¥\(money(entry.amount))")
                .font(.body.weight(.bold))
                .foregroundStyle(entry.isIncome
                                 ? Color(red: 0.16, green: 0.55, blue: 0.38) : .primary)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - 记一笔

struct AddEntryView: View {
    @EnvironmentObject var store: LedgerStore
    @Environment(\.dismiss) var dismiss
    @State private var isIncome = false
    @State private var amountText = ""
    @State private var category = expenseCategories[0].name
    @State private var note = ""
    @State private var date = Date()
    @FocusState private var amountFocused: Bool

    private var categories: [Category] {
        isIncome ? incomeCategories : expenseCategories
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("类型", selection: $isIncome) {
                        Text("支出").tag(false)
                        Text("收入").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: isIncome) { _, _ in
                        category = categories[0].name
                    }
                    HStack {
                        Text("¥").font(.title2.weight(.bold))
                        TextField("0", text: $amountText)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 34, weight: .heavy))
                            .focused($amountFocused)
                    }
                }
                Section("分类") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 12)],
                              spacing: 14) {
                        ForEach(categories) { cat in
                            Button { category = cat.name } label: {
                                VStack(spacing: 5) {
                                    Image(systemName: cat.icon)
                                        .foregroundStyle(.white)
                                        .frame(width: 44, height: 44)
                                        .background(cat.color, in: Circle())
                                        .overlay(
                                            Circle().stroke(
                                                category == cat.name ? Color.primary : .clear,
                                                lineWidth: 2.5)
                                        )
                                    Text(cat.name).font(.caption)
                                        .foregroundStyle(.primary)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
                Section {
                    TextField("备注（可选）", text: $note)
                    DatePicker("日期", selection: $date, displayedComponents: .date)
                }
            }
            .navigationTitle("记一笔")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") { save() }
                        .disabled((Double(amountText) ?? 0) <= 0)
                }
            }
            .onAppear { amountFocused = true }
        }
    }

    private func save() {
        guard let amount = Double(amountText), amount > 0 else { return }
        store.add(Entry(amount: amount, isIncome: isIncome,
                        category: category, note: note, date: date))
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        dismiss()
    }
}

// MARK: - 统计

struct StatsView: View {
    @EnvironmentObject var store: LedgerStore
    @State private var monthOffset = 0
    @State private var budgetText = ""

    private var shownMonth: Date {
        Calendar.current.date(byAdding: .month, value: monthOffset, to: Date()) ?? Date()
    }

    var body: some View {
        let monthEntries = store.entries(inMonthOf: shownMonth)
        let expenses = monthEntries.filter { !$0.isIncome }
        let total = expenses.reduce(0) { $0 + $1.amount }
        let byCategory = Dictionary(grouping: expenses, by: \.category)
            .map { (name: $0.key, sum: $0.value.reduce(0) { $0 + $1.amount }) }
            .sorted { $0.sum > $1.sum }
        let days = Calendar.current.range(of: .day, in: .month, for: shownMonth)?.count ?? 30

        NavigationStack {
            List {
                Section {
                    HStack {
                        Button { monthOffset -= 1 } label: {
                            Image(systemName: "chevron.left")
                                .frame(width: 44, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Spacer()
                        Text(monthTitle(shownMonth)).font(.headline)
                        Spacer()
                        Button { monthOffset += 1 } label: {
                            Image(systemName: "chevron.right")
                                .frame(width: 44, height: 36)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(monthOffset >= 0)
                    }
                    HStack {
                        statCell("总支出", "¥\(money(total))")
                        Spacer()
                        statCell("日均", "¥\(money(total / Double(days)))")
                        Spacer()
                        statCell("笔数", "\(expenses.count)")
                    }
                    .padding(.vertical, 4)
                }
                Section("支出分类") {
                    if byCategory.isEmpty {
                        Text("这个月还没有支出").foregroundStyle(.secondary)
                    }
                    ForEach(byCategory, id: \.name) { item in
                        let cat = categoryNamed(item.name)
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Image(systemName: cat.icon).foregroundStyle(cat.color)
                                Text(item.name)
                                Spacer()
                                Text("¥\(money(item.sum))").fontWeight(.semibold)
                                Text("\(total > 0 ? Int(item.sum / total * 100) : 0)%")
                                    .foregroundStyle(.secondary).font(.caption)
                                    .frame(width: 38, alignment: .trailing)
                            }
                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule().fill(Color.secondary.opacity(0.15))
                                    Capsule().fill(cat.color)
                                        .frame(width: geo.size.width *
                                               (total > 0 ? item.sum / total : 0))
                                }
                            }
                            .frame(height: 6)
                        }
                        .padding(.vertical, 3)
                    }
                }
                Section("月预算") {
                    HStack {
                        Text("¥")
                        TextField("1500", text: $budgetText)
                            .keyboardType(.decimalPad)
                        Button("保存") {
                            if let v = Double(budgetText) { store.monthlyBudget = v }
                        }
                    }
                    Text("当前预算 ¥\(money(store.monthlyBudget))，账本页会显示使用进度")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("统计")
            .onAppear { budgetText = money(store.monthlyBudget) }
        }
    }

    private func statCell(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title3.weight(.bold))
        }
    }

    private func monthTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        f.dateFormat = "yyyy年M月"
        return f.string(from: date)
    }
}

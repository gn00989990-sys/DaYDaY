import SwiftUI

struct MoneyView: View {
    @EnvironmentObject var store: Store
    /// v1-125/126: red 「儲存並返主頁」返主頁。
    /// v1-289 底欄刪咗:有closure就叫closure,冇就dismiss返月曆。
    var onSaveHome: (() -> Void)? = nil
    @State private var tab = 0
    @State private var month: Date = Date().dayStart
    private let tabLabels = ["🧮 記數", "🛒 購物清單", "💸 每月開支", "💼 人工·OT"]
    var body: some View {
        // v1-289 背景層放喺最底跟主頁(v1-288淨係加homeList288
        // 喺VStack,冇背景層所以實機冇效);四版List各自pageList289
        // 透明+卡半透明。底欄刪咗之後記數只係由月曆push入嚟,
        // 唔再自己包NavigationStack(巢狀stack會冇返回掣/雙導航欄),
        // 用返月曆外層stack,㩒返回就返月曆。
            ZStack {
                PageBackgroundView(page: .money)
                VStack {
                // Large UI scale: 2x2 tab grid so labels stay readable (v1-126).
                if store.data.settings.uiScale >= 1.5 {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                        ForEach(0..<4, id: \.self) { i in
                            Button(tabLabels[i]) { tab = i }
                                .font(.headline)
                                .frame(maxWidth: .infinity, minHeight: 48)
                                .background(tab == i ? Color(hex: store.data.settings.themeHex)
                                                     : Color(.secondarySystemBackground).opacity(0.65))
                                // v298 主題色可以係淺色,揀中字色跟主題色底走
                                .foregroundColor(tab == i
                                    ? Color(hex: store.data.settings.themeHex).readableTextColor
                                    : .primary)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                    }.padding(.horizontal)
                } else {
                    Picker("", selection: $tab) {
                        ForEach(0..<4, id: \.self) { i in Text(tabLabels[i]).tag(i) }
                    }.pickerStyle(.segmented).padding(.horizontal)
                }
                HStack {
                    Button { month = month.adding(months: -1) } label: { Image(systemName: "chevron.left") }
                    Spacer()
                    Text("\(Calendar.hk.component(.year, from: month))年\(Calendar.hk.component(.month, from: month))月").bold()
                    Spacer()
                    Button { month = month.adding(months: 1) } label: { Image(systemName: "chevron.right") }
                }.padding(.horizontal)
                switch tab {
                case 0: ExpenseTab(month: month, onSaveHome: onSaveHome)
                case 1: ShoppingTab()
                case 2: FixedTab(month: month)
                default: PayTab(month: $month) // v314 人工頁自己上/下月
                }
                }
            }
            .navigationTitle(store.t("money"))
            .navigationBarTitleDisplayMode(.inline)
            // v1-289 導航欄底透明,背景圖透到上頂
            .toolbarBackground(.hidden, for: .navigationBar)
    }
}

struct OverviewCard: View {
    @EnvironmentObject var store: Store
    let month: Date
    var body: some View {
        let m = store.monthMoney(month)
        VStack(alignment: .leading, spacing: 3) {
            Text("🔗 本月互通總覽").bold()
            row("本月人工", m.pay); row("本月收入", m.income)
            row("日常支出", -m.expense); row("固定開支", -m.fixed)
            Divider()
            HStack { Text("綜合淨額").bold(); Spacer(); Text(money(m.net)).bold()
                .foregroundColor(m.net >= 0 ? .green : .red) }
            Text("綜合淨額 = 人工 + 收入 - 日常支出 - 固定開支（人工唔好同記數收入重覆入）")
                .font(.caption2).foregroundColor(.secondary)
        }
    }
    private func row(_ label: String, _ cents: Int) -> some View {
        HStack { Text(label); Spacer(); Text(money(cents)) }.font(.subheadline)
    }
}

struct ExpenseTab: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss289
    let month: Date
    var onSaveHome: (() -> Void)? = nil
    @State private var saveError = ""
    @State private var amountText = ""
    @State private var isIncome = false
    @State private var category = ""
    @State private var note = ""
    @State private var date = Date().dayStart
    @State private var editing: Expense? = nil
    @State private var showCustomCat = false
    @State private var editingCat: CustomCategory? = nil
    @State private var deletingCat: CustomCategory? = nil

    var body: some View {
        List {
            Section("新增紀錄") {
                // v313 日期自己一行,擺支出/收入上面
                DatePicker("日期", selection: $date, displayedComponents: .date)
                Picker("", selection: $isIncome) {
                    Text("支出").tag(false); Text("收入").tag(true)
                }.pickerStyle(.segmented)
                calculatorCard
                calculatorKeys
                Text("種類（必須選擇）").font(.caption).foregroundColor(category.isEmpty ? .red : .secondary)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
                    ForEach(visibleCategories, id: \.self) { c in
                        Text(c).font(.caption).padding(6)
                            .frame(maxWidth: .infinity)
                            .background(category == c ? Color(hex: store.data.settings.themeHex) : Color(.secondarySystemBackground).opacity(0.65))
                            .foregroundColor(category == c
                                ? Color(hex: store.data.settings.themeHex).readableTextColor
                                : .primary)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                            .onTapGesture { category = c }
                            .contextMenu {
                                if let cc = customCat(label: c) {
                                    Button("編輯自訂種類") { editingCat = cc }
                                    Button("刪除自訂種類", role: .destructive) { deletingCat = cc }
                                }
                            }
                    }
                    Text("＋ 自訂種類").font(.caption.bold()).padding(6)
                        .frame(maxWidth: .infinity)
                        .background(Color(hex: store.data.settings.themeHex).opacity(0.15))
                        .foregroundColor(Color(hex: store.data.settings.themeHex))
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        .onTapGesture { showCustomCat = true }
                }
                Text("長按自訂種類可編輯／刪除").font(.caption2).foregroundColor(.secondary)
                TextField("內容（選填）", text: $note)
                if !saveError.isEmpty {
                    Text(saveError).font(.caption).foregroundColor(.red)
                }
                // Save buttons are red app-wide (v1-126 parity).
                Button { _ = save() } label: {
                    Text("✓ 儲存").bold().frame(maxWidth: .infinity, minHeight: 44)
                }
                .background(canSave ? Color.red : Color.gray.opacity(0.4))
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(!canSave)
                Button {
                    // Only go home when the record actually saved;
                    // on failure stay on this page with a prompt (v1-125).
                    // v1-289 底欄刪咗,記數由月曆標籤條push入嚟,
                    // 冇onSaveHome就dismiss返月曆頁
                    if save() {
                        if let onSaveHome { onSaveHome() } else { dismiss289() }
                    }
                } label: {
                    Text("✓ 儲存並返主頁").bold().frame(maxWidth: .infinity, minHeight: 48)
                }
                .background(canSave ? Color.red : Color.gray.opacity(0.4))
                .foregroundColor(.white)
                .clipShape(RoundedRectangle(cornerRadius: 12))
                .disabled(!canSave)
            }
            // v313 本月互通總覽/本月統計/本月紀錄搬去每月開支頁,記數頁淨輸入
        }
        .pageList289() // v1-289 記數版List透明+卡半透明,背景圖透出
        .sheet(item: $editing) { e in ExpenseEditView(expense: e) }
        .sheet(isPresented: $showCustomCat) {
            CustomCategoryEditView(cat: CustomCategory(scope: isIncome ? 1 : 0), isNew: true) { saved in
                category = saved.label
            }
        }
        .sheet(item: $editingCat) { cc in
            CustomCategoryEditView(cat: cc, isNew: false) { saved in
                category = saved.label
            }
        }
        .confirmationDialog("刪除自訂種類？", isPresented: Binding(
            get: { deletingCat != nil }, set: { if !$0 { deletingCat = nil } })) {
            Button("確定刪除", role: .destructive) {
                if let cc = deletingCat {
                    // records keep category name + catEmoji snapshot
                    store.data.customCategories.removeAll { $0.id == cc.id }
                    if category == cc.label { category = "" }
                }
                deletingCat = nil
            }
            Button("取消", role: .cancel) { deletingCat = nil }
        } message: {
            if let cc = deletingCat {
                let n = store.data.expenses.filter { $0.category == cc.label }.count
                Text("有 \(n) 筆紀錄用緊「\(cc.label)」，紀錄會保留種類名同圖示，唔會唔見。")
            }
        }
    }

    // v1-49 custom categories merged with presets by scope
    private var visibleCategories: [String] {
        let presets = isIncome ? incomeCategories : expenseCategories
        let customs = store.data.customCategories
            .filter { $0.scope == 2 || $0.scope == (isIncome ? 1 : 0) }
            .map { $0.label }
        return presets + customs.filter { !presets.contains($0) }
    }
    private func customCat(label: String) -> CustomCategory? {
        store.data.customCategories.first { $0.label == label }
    }

    // v1-48 beautified calculator with live result
    private var liveResult: (text: String, hint: String, ok: Bool) {
        let raw = amountText
        if raw.isEmpty { return ("= 0.00", isIncome ? "收入 · HK$0.00" : "支出 · HK$0.00", false) }
        var trimmed = raw
        var incomplete = false
        while let last = trimmed.last, "+-×÷*/.".contains(last) {
            trimmed.removeLast(); incomplete = true
        }
        if trimmed.contains("÷0") && evalAmount(trimmed) == nil {
            return ("= —", "唔可以除以零", false)
        }
        guard let cents = evalAmount(trimmed) else {
            return ("= —", "未計完，繼續入數", false)
        }
        let value = Double(cents) / 100
        let fmt = NumberFormatter()
        fmt.numberStyle = .decimal
        fmt.minimumFractionDigits = 2
        fmt.maximumFractionDigits = 2
        let num = fmt.string(from: NSNumber(value: value)) ?? String(format: "%.2f", value)
        if cents <= 0 { return ("= \(num)", "金額要大過 0", false) }
        if incomplete { return ("= \(num)", "未計完，繼續入數", true) }
        return ("= \(num)", (isIncome ? "收入" : "支出") + " · HK$\(num)", true)
    }
    private var prettyExpression: String {
        if amountText.isEmpty { return "0" }
        var out = ""
        var num = ""
        func flush() {
            if let v = Double(num) {
                let fmt = NumberFormatter()
                fmt.numberStyle = .decimal
                fmt.maximumFractionDigits = 2
                out += fmt.string(from: NSNumber(value: v)) ?? num
            } else { out += num }
            num = ""
        }
        for ch in amountText {
            if "+-×÷".contains(ch) {
                flush()
                out += " \(ch) "
            } else { num.append(ch) }
        }
        flush()
        return out
    }
    private var calculatorCard: some View {
        let live = liveResult
        return VStack(alignment: .trailing, spacing: 4) {
            HStack {
                Text(isIncome ? "收入" : "支出")
                    .font(.caption.bold()).foregroundColor(.white)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Color.green)   // expense is green too (Android v1-111)
                    .clipShape(Capsule())
                Text("⚡ 即時計算").font(.caption).foregroundColor(.secondary)
                Spacer()
            }
            Text(prettyExpression)
                .font(.title2.bold())
                .lineLimit(1).minimumScaleFactor(0.5)
                .frame(maxWidth: .infinity, alignment: .trailing)
            Divider()
            HStack {
                Text(live.hint).font(.caption).foregroundColor(.secondary)
                Spacer()
                Text(live.text)
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(live.ok ? .green : .secondary)
                    .lineLimit(1).minimumScaleFactor(0.5)
            }
        }
        .padding(12)
        .background(LinearGradient(colors: [Color(hex: store.data.settings.themeHex).opacity(0.18),
                                            Color(.secondarySystemBackground).opacity(0.55)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private var calculatorKeys: some View {
        let rows: [[String]] = [
            ["C", "⌫", "÷", "×"],
            ["7", "8", "9", "-"],
            ["4", "5", "6", "+"],
            ["1", "2", "3", "="],
            ["00", "0", ".", "✓"],
        ]
        return VStack(spacing: 8) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(row, id: \.self) { key in
                        Button { pressKey(key) } label: {
                            Text(key)
                                .font(.title3.bold())
                                .frame(maxWidth: .infinity, minHeight: 52)
                                .background(keyColor(key))
                                .foregroundColor(keyForeground(key))
                                .clipShape(RoundedRectangle(cornerRadius: 14))
                        }
                        .buttonStyle(CalcKeyStyle())
                    }
                }
            }
        }
        .padding(10)
        .background(Color(.secondarySystemBackground).opacity(0.6))
        .clipShape(RoundedRectangle(cornerRadius: 16))
    }
    private func keyColor(_ key: String) -> Color {
        switch key {
        case "=": return Color(hex: store.data.settings.themeHex)
        case "✓": return .green
        case "C": return Color.red.opacity(0.15)
        case "⌫": return Color(.systemGray5)
        case "÷", "×", "-", "+": return Color(hex: store.data.settings.themeHex).opacity(0.18)
        default: return Color(.systemBackground)
        }
    }
    private func keyForeground(_ key: String) -> Color {
        switch key {
        case "=": return Color(hex: store.data.settings.themeHex).readableTextColor
        case "✓": return .white
        case "C": return .red
        case "÷", "×", "-", "+": return Color(hex: store.data.settings.themeHex)
        default: return .primary
        }
    }
    private func pressKey(_ key: String) {
        switch key {
        case "C": amountText = ""
        case "⌫": if !amountText.isEmpty { amountText.removeLast() }
        case "=":
            if let cents = evalAmount(amountText) {
                amountText = String(format: "%.2f", Double(cents) / 100)
            }
        case "✓": save()
        case "÷", "×", "-", "+":
            if amountText.isEmpty && key != "-" { return }
            if let last = amountText.last, "+-×÷".contains(last) { amountText.removeLast() }
            amountText += key
        case ".":
            let parts = amountText.split(whereSeparator: { "+-×÷".contains($0) })
            if parts.last?.contains(".") == true { return }
            amountText += amountText.isEmpty || "+-×÷".contains(amountText.last ?? " ") ? "0." : "."
        default:
            amountText += key
        }
    }
    private func categoryTotals(_ exps: [Expense]) -> [(String, Int)] {
        var dict: [String: Int] = [:]
        for e in exps where !e.isIncome { dict[e.category, default: 0] += e.amountCents }
        return dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }
    private var canSave: Bool {
        !category.isEmpty && (evalAmount(amountText) ?? 0) > 0
    }
    @discardableResult
    private func save() -> Bool {
        guard let cents = evalAmount(amountText), cents > 0 else {
            saveError = "儲存失敗：金額要大過 0"; return false
        }
        guard !category.isEmpty else {
            saveError = "儲存失敗：未揀種類"; return false
        }
        store.data.expenses.append(Expense(date: date.dayStart, amountCents: cents,
                                           isIncome: isIncome, category: category,
                                           catEmoji: firstEmoji(category), note: note))
        amountText = ""; note = ""; category = ""; saveError = ""
        AdsManager.shared.recordCountingAction(source: .expense, adsRemoved: store.adsRemovedEffective) // v315
        return true
    }
}

/// Evaluate simple + - * / expressions, return cents
func evalAmount(_ text: String) -> Int? {
    let s = text.replacingOccurrences(of: "×", with: "*").replacingOccurrences(of: "÷", with: "/")
        .replacingOccurrences(of: " ", with: "")
    guard !s.isEmpty else { return nil }
    // tokenise
    var tokens: [String] = []
    var cur = ""
    for ch in s {
        if "+-*/".contains(ch) {
            if cur.isEmpty && ch == "-" { cur = "-"; continue }
            guard !cur.isEmpty else { return nil }
            tokens.append(cur); tokens.append(String(ch)); cur = ""
        } else if ch.isNumber || ch == "." { cur.append(ch) }
        else { return nil }
    }
    guard !cur.isEmpty else { return nil }
    tokens.append(cur)
    var nums: [Double] = []
    var ops: [String] = []
    for (i, tok) in tokens.enumerated() {
        if i % 2 == 0 {
            guard let v = Double(tok) else { return nil }
            nums.append(v)
        } else { ops.append(tok) }
    }
    guard nums.count == ops.count + 1 else { return nil }
    // * / first
    var i = 0
    while i < ops.count {
        if ops[i] == "*" || ops[i] == "/" {
            if ops[i] == "/" && nums[i + 1] == 0 { return nil }
            nums[i] = ops[i] == "*" ? nums[i] * nums[i + 1] : nums[i] / nums[i + 1]
            nums.remove(at: i + 1); ops.remove(at: i)
        } else { i += 1 }
    }
    var result = nums[0]
    for (j, op) in ops.enumerated() {
        result = op == "+" ? result + nums[j + 1] : result - nums[j + 1]
    }
    return Int((result * 100).rounded())
}

struct ExpenseEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var expense: Expense
    @State private var amountText: String = ""
    private var editCategories: [String] {
        var list = expense.isIncome ? incomeCategories : expenseCategories
        for cc in store.data.customCategories
        where cc.scope == 2 || cc.scope == (expense.isIncome ? 1 : 0) {
            if !list.contains(cc.label) { list.append(cc.label) }
        }
        if !expense.category.isEmpty && !list.contains(expense.category) {
            list.append(expense.category)   // deleted custom category: keep selectable
        }
        return list
    }
    var body: some View {
        NavigationStack {
            ZStack {
                PageBackgroundView(page: .money)
            Form {
                TextField("金額", text: $amountText).keyboardType(.decimalPad)
                Picker("種類", selection: $expense.category) {
                    ForEach(editCategories, id: \.self) { Text($0).tag($0) }
                }
                TextField("內容", text: $expense.note)
                DatePicker("日期", selection: $expense.date, displayedComponents: .date)
            }
            .pageList289()
            }
            .navigationTitle("編輯紀錄")
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        if let c = evalAmount(amountText) { expense.amountCents = c }
                        expense.catEmoji = firstEmoji(expense.category)
                        if let idx = store.data.expenses.firstIndex(where: { $0.id == expense.id }) {
                            store.data.expenses[idx] = expense
                        }
                        AdsManager.shared.recordCountingAction(source: .expense, adsRemoved: store.adsRemovedEffective) // v315修改計
                        dismiss()
                    } label: { Text("儲存").bold().foregroundColor(.red) }
                }
            }
            .onAppear { amountText = String(format: "%.2f", Double(expense.amountCents) / 100) }
        }
    }
}

struct ShoppingTab: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var priceText = ""
    var body: some View {
        List {
            Section("新增") {
                TextField("名稱", text: $name)
                TextField("預計單價", text: $priceText).keyboardType(.decimalPad)
                Button { 
                    guard !name.isEmpty else { return }
                    store.data.shopping.append(ShoppingItem(name: name, priceCents: evalAmount(priceText) ?? 0))
                    name = ""; priceText = ""
                } label: { Text("加入清單").bold().foregroundColor(.red) }
            }
            Section("清單") {
                ForEach(store.data.shopping.sorted { !$0.bought && $1.bought }) { item in
                    HStack {
                        Button { toggle(item) } label: {
                            Image(systemName: item.bought ? "checkmark.square.fill" : "square")
                        }
                        Text(item.name).strikethrough(item.bought)
                        if item.recorded { Text("✅已記入").font(.caption2).foregroundColor(.green) }
                        Spacer()
                        Stepper("x\(item.qty)", value: qtyBinding(item), in: 1...99).fixedSize()
                        Text(money(item.priceCents * item.qty)).foregroundColor(.secondary)
                    }
                }
                .onDelete { idx in
                    let sorted = store.data.shopping.sorted { !$0.bought && $1.bought }
                    for i in idx { store.data.shopping.removeAll { $0.id == sorted[i].id } }
                }
                let unbought = store.data.shopping.filter { !$0.bought }.reduce(0) { $0 + $1.priceCents * $1.qty }
                Text("未買總額 \(money(unbought))")
                Button { recordBought() } label: {
                    Text("🧾 將已買記入記數").bold().foregroundColor(.red)
                }
                    .disabled(!store.data.shopping.contains { $0.bought && !$0.recorded })
                Button("清除已買", role: .destructive) {
                    store.data.shopping.removeAll { $0.bought }
                }
            }
        }
        .pageList289() // v1-289 購物清單版List透明+卡半透明
    }
    private func toggle(_ item: ShoppingItem) {
        if let i = store.data.shopping.firstIndex(where: { $0.id == item.id }) {
            store.data.shopping[i].bought.toggle()
        }
    }
    private func qtyBinding(_ item: ShoppingItem) -> Binding<Int> {
        Binding(get: { store.data.shopping.first(where: { $0.id == item.id })?.qty ?? 1 },
                set: { v in
                    if let i = store.data.shopping.firstIndex(where: { $0.id == item.id }) {
                        store.data.shopping[i].qty = v
                    }
                })
    }
    private func recordBought() {
        let items = store.data.shopping.filter { $0.bought && !$0.recorded }
        let total = items.reduce(0) { $0 + $1.priceCents * $1.qty }
        guard total > 0 else { return }
        store.data.expenses.append(Expense(date: Date().dayStart, amountCents: total, isIncome: false,
                                           category: "🛍️購物",
                                           note: items.map { $0.name }.joined(separator: "、")))
        for item in items {
            if let i = store.data.shopping.firstIndex(where: { $0.id == item.id }) {
                store.data.shopping[i].recorded = true
            }
        }
    }
}

struct FixedTab: View {
    @EnvironmentObject var store: Store
    let month: Date
    @State private var name = ""
    @State private var amountText = ""
    @State private var selectedTags313: Set<String> = []
    @State private var editing313: Expense? = nil
    @State private var expanded314 = true // v314 當月記數-/+摺疊,預設開

    private var exps313: [Expense] { store.monthExpenses(month) }
    private func tagKey313(_ e: Expense) -> String {
        e.category + "|" + (e.isIncome ? "1" : "0")
    }
    private var allTags313: [String] {
        Array(Set(exps313.map { tagKey313($0) })).sorted()
    }
    private var filtered313: [Expense] {
        selectedTags313.isEmpty ? exps313
            : exps313.filter { selectedTags313.contains(tagKey313($0)) }
    }
    private func totals313(_ list: [Expense]) -> (out: Int, inc: Int) {
        (list.filter { !$0.isIncome }.reduce(0) { $0 + $1.amountCents },
         list.filter { $0.isIncome }.reduce(0) { $0 + $1.amountCents })
    }
    private func kindTotals313(income: Bool) -> [(String, Int)] {
        var dict: [String: Int] = [:]
        for e in exps313 where e.isIncome == income {
            dict[e.category, default: 0] += e.amountCents
        }
        return dict.sorted { $0.value > $1.value }.map { ($0.key, $0.value) }
    }
    private func statRow313(_ label: String, _ cents: Int,
                            color: Color = .primary, bold: Bool = false) -> some View {
        HStack {
            Text(label).fontWeight(bold ? .bold : .regular)
            Spacer()
            Text(money(cents)).fontWeight(bold ? .bold : .regular)
                .foregroundColor(color)
        }.font(.subheadline)
    }

    var body: some View {
        // v313 每月開支頁淨要八組,每組一次唔重覆:
        // 固定開支/開支列表/成個月統計/本月互通總覽/
        // 按標籤統計/當月記數連+掣/支出種類/收入種類。
        // 每日總結唔搬嚟呢頁。
        List {
            // v314 開支列表最頂每月總結
            Section("📅 每月總結") {
                let m = store.monthMoney(month)
                statRow313("開支總計（日常+固定）", m.expense + m.fixed, bold: true)
                statRow313("人工 + 收入", m.pay + m.income)
                statRow313("結餘", m.net,
                           color: m.net >= 0 ? .green : .red, bold: true)
            }
            Section("📌 固定開支（每月）") {
                ForEach(store.data.fixed) { item in
                    HStack { Text(item.name); Spacer()
                        Text(money(item.amountCents)).foregroundColor(.red) }
                        .font(.subheadline)
                }
                .onDelete { store.data.fixed.remove(atOffsets: $0) }
                statRow313("固定開支總數",
                           store.data.fixed.reduce(0) { $0 + $1.amountCents },
                           bold: true)
                TextField("名稱（例如供樓／停車場／電費）", text: $name)
                TextField("金額", text: $amountText).keyboardType(.decimalPad)
                Button {
                    guard !name.isEmpty, let c = evalAmount(amountText) else { return }
                    store.data.fixed.append(FixedItem(name: name, amountCents: c))
                    name = ""; amountText = ""
                } label: { Text("＋ 新增固定開支").bold().foregroundColor(.red) }
            }
            Section("💸 開支列表") {
                let m = store.monthMoney(month)
                statRow313("固定開支總數", m.fixed)
                statRow313("本月日常支出", m.expense)
                statRow313("開支總計", m.expense + m.fixed, bold: true)
                statRow313("本月收入", m.income)
                statRow313("本月人工", m.pay)
                statRow313("人工 + 收入", m.pay + m.income)
                statRow313("結餘", m.net,
                           color: m.net >= 0 ? .green : .red, bold: true)
                HStack {
                    Text("每月預算上限")
                    Spacer()
                    TextField("0 = 不設", value: Binding(
                        get: { Double(store.data.pay.budgetCapCents) / 100 },
                        set: { store.data.pay.budgetCapCents = Int($0 * 100) }),
                        format: .number).keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                }.font(.subheadline)
                if store.data.pay.budgetCapCents > 0 {
                    let total = m.expense + m.fixed
                    Text(total > store.data.pay.budgetCapCents
                         ? "⚠️ 已超支 \(money(total - store.data.pay.budgetCapCents))"
                         : "仲剩 \(money(store.data.pay.budgetCapCents - total))")
                        .font(.subheadline)
                        .foregroundColor(total > store.data.pay.budgetCapCents ? .red : .green)
                } else {
                    Text("未設定預算上限。Set 個每月上限，呢度會顯示用咗幾多、剩幾多。")
                        .font(.caption).foregroundColor(.secondary)
                }
            }
            Section("📊 成個月統計") {
                let t = totals313(exps313)
                statRow313("總支出", t.out, color: .red)
                statRow313("總收入", t.inc, color: .green)
                statRow313("淨額", t.inc - t.out,
                           color: t.inc - t.out >= 0 ? .green : .red, bold: true)
                let cal = Calendar.hk
                let daysInMonth = cal.range(of: .day, in: .month, for: month)?.count ?? 30
                let isCurrent = cal.isDate(month, equalTo: Date(), toGranularity: .month)
                let elapsed = isCurrent ? max(cal.component(.day, from: Date()), 1)
                                        : daysInMonth
                Text("紀錄：\(exps313.count) 筆 · 每日平均支出：\(money(t.out / elapsed))（計到今日）")
                    .font(.subheadline)
            }
            Section { OverviewCard(month: month) }
            Section {
                // v313 按標籤統計同其他統計同一款(Section+subheadline行),
                // 揀邊隻標籤淨睇邊隻,可多選;冇揀顯示全部。
                HStack {
                    Text("揀標籤可單選或者多選，即時計總和；冇揀就顯示全部。")
                        .font(.caption).foregroundColor(.secondary)
                    Spacer()
                    Button("全選") { selectedTags313 = Set(allTags313) }
                        .font(.caption.bold())
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color(hex: store.data.settings.themeHex).opacity(0.18))
                        .clipShape(Capsule())
                    Button("清除") { selectedTags313 = [] }
                        .font(.caption.bold())
                        .padding(.horizontal, 10).padding(.vertical, 5)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(Capsule())
                }
                LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3),
                          spacing: 6) {
                    ForEach(allTags313, id: \.self) { key in
                        let parts = key.split(separator: "|")
                        let label = "\(parts.first ?? "")·\(parts.last == "1" ? "收入" : "支出")"
                        // v314 標籤掣突顯:揀中深色+粗邊+粗字,未揀淡啲
                        Text(label)
                            .font(selectedTags313.contains(key)
                                  ? .caption.bold() : .caption)
                            .padding(7)
                            .frame(maxWidth: .infinity)
                            .background(selectedTags313.contains(key)
                                ? Color(hex: store.data.settings.themeHex)
                                : Color(.secondarySystemBackground).opacity(0.4))
                            .foregroundColor(selectedTags313.contains(key)
                                ? Color(hex: store.data.settings.themeHex).readableTextColor
                                : .secondary)
                            .clipShape(RoundedRectangle(cornerRadius: 9))
                            .overlay(RoundedRectangle(cornerRadius: 9)
                                .stroke(selectedTags313.contains(key)
                                        ? Color(hex: store.data.settings.themeHex)
                                        : Color.secondary.opacity(0.25),
                                        lineWidth: selectedTags313.contains(key) ? 2.5 : 1))
                            .shadow(color: selectedTags313.contains(key)
                                    ? Color(hex: store.data.settings.themeHex).opacity(0.45)
                                    : .clear, radius: 4)
                            .onTapGesture {
                                if selectedTags313.contains(key) {
                                    selectedTags313.remove(key)
                                } else { selectedTags313.insert(key) }
                            }
                    }
                }
                let all = totals313(exps313)
                let sel = totals313(filtered313)
                Text(selectedTags313.isEmpty ? "未揀標籤，顯示全部"
                     : "已揀 \(selectedTags313.count) 隻標籤")
                    .font(.subheadline)
                statRow313("標籤支出總和", sel.out, color: .red)
                if all.out > 0 {
                    Text("佔本月支出 \(String(format: "%.1f", Double(sel.out) * 100 / Double(all.out)))%")
                        .font(.caption).foregroundColor(.red)
                }
                statRow313("標籤收入總和", sel.inc, color: .green)
                if all.inc > 0 {
                    Text("佔本月收入 \(String(format: "%.1f", Double(sel.inc) * 100 / Double(all.inc)))%")
                        .font(.caption).foregroundColor(.green)
                }
                Text("共 \(filtered313.count) 筆").font(.subheadline)
                ForEach(allTags313.filter {
                    selectedTags313.isEmpty || selectedTags313.contains($0)
                }, id: \.self) { key in
                    let list = exps313.filter { tagKey313($0) == key }
                    let total = list.reduce(0) { $0 + $1.amountCents }
                    let income = key.hasSuffix("|1")
                    let base = income ? all.inc : all.out
                    HStack {
                        Text("\(key.split(separator: "|").first ?? "")·\(income ? "收入" : "支出")（\(list.count) 筆）")
                        Spacer()
                        Text((income ? "+" : "-") + money(total)
                             + (base > 0 ? "（\(String(format: "%.1f", Double(total) * 100 / Double(base)))%）" : ""))
                            .foregroundColor(income ? .green : .red)
                    }.font(.subheadline)
                }
            } header: {
                Text("🏷️ 按標籤統計")
            }
            Section {
                if expanded314 {
                ForEach(filtered313.sorted { $0.date > $1.date }) { e in
                    HStack {
                        Text(e.category)
                        VStack(alignment: .leading) {
                            Text(e.note.isEmpty ? e.category : e.note)
                            Text(e.date.key).font(.caption2)
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Text((e.isIncome ? "+" : "-") + money(e.amountCents))
                            .foregroundColor(e.isIncome ? .green : .red)
                    }.font(.subheadline)
                    .contentShape(Rectangle())
                    .onTapGesture { editing313 = e }
                }
                .onDelete { idx in
                    let sorted = filtered313.sorted { $0.date > $1.date }
                    for i in idx {
                        store.data.expenses.removeAll { $0.id == sorted[i].id }
                    }
                }
                }
            } header: {
                HStack {
                    Text("🧾 當月記數")
                    Spacer()
                    // v314 -收起/+開返,唔再飛去記數頁
                    Button { withAnimation { expanded314.toggle() } } label: {
                        Image(systemName: expanded314
                              ? "minus.circle.fill" : "plus.circle.fill")
                            .font(.title2)
                    }
                    .accessibilityLabel(expanded314 ? "收起當月記數" : "開返當月記數")
                }
            }
            Section("支出種類（撳種類睇嗰類紀錄）") {
                let total = totals313(exps313).out
                ForEach(kindTotals313(income: false), id: \.0) { name, cents in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name); Spacer()
                            Text(money(cents)
                                 + (total > 0 ? "（\(String(format: "%.1f", Double(cents) * 100 / Double(total)))%）" : ""))
                        }.font(.subheadline)
                        ProgressView(value: total > 0 ? Double(cents) / Double(total) : 0)
                            .tint(.blue)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { selectedTags313 = [name + "|0"] }
                }
            }
            Section("收入種類（撳種類睇嗰類紀錄）") {
                let total = totals313(exps313).inc
                ForEach(kindTotals313(income: true), id: \.0) { name, cents in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(name); Spacer()
                            Text(money(cents)
                                 + (total > 0 ? "（\(String(format: "%.1f", Double(cents) * 100 / Double(total)))%）" : ""))
                        }.font(.subheadline)
                        ProgressView(value: total > 0 ? Double(cents) / Double(total) : 0)
                            .tint(.green)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture { selectedTags313 = [name + "|1"] }
                }
            }
        }
        .pageList289() // v1-289 每月開支版List透明+卡半透明
        .sheet(item: $editing313) { e in ExpenseEditView(expense: e) }
    }
}

struct PayTab: View {
    @EnvironmentObject var store: Store
    // v314 人工·OT頁跟Android:上/下月、出糧/OT計糧估算卡、
    // 本月互通總覽、+新增項目、設定人工/OT(輸入收喺入面)
    @Binding var month: Date
    @State private var rowName = ""
    @State private var rowAmount = ""
    @State private var rowDeduction = false
    @State private var showAdd314 = false
    @State private var showSettings314 = false

    private var shiftDays314: [(String, Int)] {
        let cal = Calendar.hk
        var counts: [String: Int] = [:]
        if let range = cal.range(of: .day, in: .month, for: month),
           let first = cal.date(from: cal.dateComponents([.year, .month], from: month)) {
            for d in range {
                counts[store.shift(on: first.adding(days: d - 1)), default: 0] += 1
            }
        }
        return store.allShiftNames.map { ($0, counts[$0] ?? 0) }
    }
    private var shiftSubtotal314: Int {
        shiftDays314.reduce(0) {
            $0 + $1.1 * (store.data.pay.shiftPayCents[$1.0] ?? 0)
        }
    }
    private var otTotal314: Int {
        Int(Double(store.data.pay.otRateCents) * store.data.pay.otHours)
    }

    var body: some View {
        List {
            Section {
                Text("跟排班表計呢個月預計人工，同 OT 一齊計。")
                    .font(.subheadline).foregroundColor(.secondary)
                HStack {
                    Button { month = month.adding(months: -1) } label: {
                        Text("◀ 上個月").bold()
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(Capsule())
                    }.buttonStyle(.plain)
                    Spacer()
                    Text("\(Calendar.hk.component(.year, from: month))年\(Calendar.hk.component(.month, from: month))月")
                        .bold()
                    Spacer()
                    Button { month = month.adding(months: 1) } label: {
                        Text("下個月 ▶").bold()
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(Capsule())
                    }.buttonStyle(.plain)
                }
            }
            Section("💼 出糧 / OT 計糧（估算）") {
                let pay = store.data.pay
                Text(pay.monthlySalaryCents > 0
                     ? "月薪：\(money(pay.monthlySalaryCents))"
                     : "月薪：（未set月薪）").font(.subheadline)
                ForEach(shiftDays314, id: \.0) { name, days in
                    let per = pay.shiftPayCents[name] ?? 0
                    Text(per > 0
                         ? "\(store.data.settings.shiftDisplayNames[name] ?? name)班 × \(days) 日（每班 \(money(per))，小計 \(money(per * days))）"
                         : "\(store.data.settings.shiftDisplayNames[name] ?? name)班 × \(days) 日（未set每班人工）")
                        .font(.subheadline)
                }
                Text("班次人工小計：\(money(shiftSubtotal314))").font(.subheadline)
                Text(pay.otRateCents > 0
                     ? "OT：\(String(format: "%g", pay.otHours)) 小時 × \(money(pay.otRateCents)) = \(money(otTotal314))"
                     : "OT：\(String(format: "%g", pay.otHours)) 小時（未set OT時薪）")
                    .font(.subheadline)
                Text("總計：月薪 \(money(pay.monthlySalaryCents)) + 班次人工 \(money(shiftSubtotal314)) + OT \(money(otTotal314))")
                    .font(.subheadline)
                Text("預計人工總數：\(money(store.monthMoney(month).pay))"
                     + (pay.monthlySalaryCents == 0 && shiftSubtotal314 == 0
                        ? "（set咗月薪或者每班人工先計到）" : ""))
                    .bold().foregroundColor(.blue)
                Text("只係估算，未計強積金、稅項等，以糧單為準。津貼、獎金、扣減可以自己加項目。")
                    .font(.caption).foregroundColor(.secondary)
            }
            Section { OverviewCard(month: month) }
            Section {
                Button {
                    withAnimation { showAdd314.toggle() }
                } label: {
                    Text("＋ 新增項目").bold().foregroundColor(.white)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color.blue)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
                ForEach(store.data.pay.customRows) { row in
                    HStack {
                        Text(row.name); Spacer()
                        Text((row.isDeduction ? "-" : "+") + money(row.amountCents))
                    }.font(.subheadline)
                }
                .onDelete { store.data.pay.customRows.remove(atOffsets: $0) }
                if showAdd314 {
                    TextField("項目名（津貼／獎金／強積金扣減…）", text: $rowName)
                    TextField("金額", text: $rowAmount).keyboardType(.decimalPad)
                    Toggle("扣減項目", isOn: $rowDeduction)
                    Button {
                        guard !rowName.isEmpty, let c = evalAmount(rowAmount) else { return }
                        store.data.pay.customRows.append(PayRow(name: rowName, amountCents: c, isDeduction: rowDeduction))
                        rowName = ""; rowAmount = ""; rowDeduction = false
                        showAdd314 = false
                    } label: { Text("＋ 新增項目").bold().foregroundColor(.red) }
                }
                Button {
                    withAnimation { showSettings314.toggle() }
                } label: {
                    Text("💼 設定人工 / OT").bold()
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }.buttonStyle(.plain)
            }
            if showSettings314 {
                Section("人工設定") {
                    moneyField("月薪", Binding(get: { store.data.pay.monthlySalaryCents },
                                               set: { store.data.pay.monthlySalaryCents = $0 }))
                    moneyField("OT 時薪", Binding(get: { store.data.pay.otRateCents },
                                                  set: { store.data.pay.otRateCents = $0 }))
                    HStack {
                        Text("本月 OT 小時"); Spacer()
                        TextField("0", value: $store.data.pay.otHours, format: .number)
                            .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
                    }
                }
                Section("每班人工（跟實際排班計）") {
                    ForEach(store.allShiftNames, id: \.self) { name in
                        moneyField("\(store.data.settings.shiftDisplayNames[name] ?? name) 班", Binding(
                            get: { store.data.pay.shiftPayCents[name] ?? 0 },
                            set: { store.data.pay.shiftPayCents[name] = $0 }))
                    }
                }
            }
        }
        .pageList289() // v1-289 人工版List透明+卡半透明
    }
    private func moneyField(_ label: String, _ cents: Binding<Int>) -> some View {
        HStack {
            Text(label); Spacer()
            TextField("0", value: Binding(get: { Double(cents.wrappedValue) / 100 },
                                          set: { cents.wrappedValue = Int($0 * 100) }),
                      format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }
}

struct CalcKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// v1-49 custom category add/edit (name + emoji icon + scope)
struct CustomCategoryEditView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    @State var cat: CustomCategory
    let isNew: Bool
    var onSave: (CustomCategory) -> Void = { _ in }
    @State private var error = ""
    var body: some View {
        NavigationStack {
            ZStack {
                PageBackgroundView(page: .money)
            Form {
                HStack {
                    Text(cat.emoji.isEmpty ? "📌" : cat.emoji)
                        .font(.largeTitle)
                        .frame(width: 56, height: 56)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    VStack(alignment: .leading) {
                        TextField("種類名（例如寵物）", text: $cat.name)
                        TextField("插圖 emoji（飛個 emoji 入去）", text: $cat.emoji)
                            .onChange(of: cat.emoji) { v in
                                let e = firstEmoji(v)
                                if !e.isEmpty && e != v { cat.emoji = e }
                            }
                    }
                }
                Picker("適用範圍", selection: $cat.scope) {
                    Text("只限支出").tag(0)
                    Text("只限收入").tag(1)
                    Text("支出收入都用").tag(2)
                }
                if !error.isEmpty { Text(error).foregroundColor(.red).font(.caption) }
            }
            .pageList289()
            }
            .navigationTitle(isNew ? "＋ 自訂種類" : "編輯自訂種類")
            .toolbarBackground(.hidden, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("取消") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: { Text("儲存").bold().foregroundColor(.red) }
                        .disabled(cat.name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }
    private func save() {
        cat.name = String(cat.name.trimmingCharacters(in: .whitespaces).prefix(12))
        if cat.emoji.isEmpty { cat.emoji = "📌" }
        let presets = expenseCategories + incomeCategories
        let dupPreset = presets.contains(cat.label)
        let dupCustom = store.data.customCategories.contains { $0.id != cat.id && $0.label == cat.label }
        if dupPreset || dupCustom { error = "唔可以同現有種類重名"; return }
        if let idx = store.data.customCategories.firstIndex(where: { $0.id == cat.id }) {
            let old = store.data.customCategories[idx]
            store.data.customCategories[idx] = cat
            if old.label != cat.label {
                for i in store.data.expenses.indices where store.data.expenses[i].category == old.label {
                    store.data.expenses[i].category = cat.label
                    store.data.expenses[i].catEmoji = cat.emoji
                }
            }
        } else {
            store.data.customCategories.append(cat)
        }
        onSave(cat)
        dismiss()
    }
}

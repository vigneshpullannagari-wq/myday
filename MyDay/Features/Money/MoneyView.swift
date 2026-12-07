import SwiftUI
import SwiftData
import Charts

struct MoneyView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var expenses: [Expense]
    @AppStorage(Prefs.monthlyBudget) private var budget = 8000.0
    @State private var month = Date().startOfMonth
    @State private var showAdd = false
    @State private var editing: Expense?
    @State private var category: String? = nil
    @State private var router = AppRouter.shared

    private var monthItems: [Expense] {
        let end = month.adding(months: 1)
        return expenses.filter { $0.date >= month && $0.date < end }
    }
    private var spent: Double { monthItems.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount } }
    private var income: Double { monthItems.filter(\.isIncome).reduce(0) { $0 + $1.amount } }

    var body: some View {
        let items = monthItems.filter { category == nil || $0.category == category }
        let grouped = Dictionary(grouping: items) { $0.date.startOfDay }.sorted { $0.key > $1.key }
        List {
            summarySection
            if !monthItems.filter({ !$0.isIncome }).isEmpty { categorySection }
            if items.isEmpty {
                ContentUnavailableView {
                    Label("No Spending", systemImage: "indianrupeesign.circle")
                } description: {
                    Text("Add an expense, or copy a bank SMS and paste it in.")
                } actions: {
                    Button("Add Expense") { showAdd = true }.buttonStyle(.borderedProminent)
                }
                .listRowBackground(Color.clear)
            }
            ForEach(grouped, id: \.key) { entry in
                Section {
                    ForEach(entry.value) { e in
                        Button { editing = e } label: { ExpenseRow(expense: e) }
                            .tint(.primary)
                            .swipeActions { Button(role: .destructive) { context.delete(e); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                } header: {
                    HStack {
                        Text(Fmt.relativeDay(entry.key))
                        Spacer()
                        Text(Fmt.money(entry.value.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount })).monospacedDigit()
                    }
                }
            }
        }
        .listSectionSpacing(.compact)
        .navigationTitle(Fmt.monthYear.string(from: month))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button { withAnimation(.snappy) { month = month.adding(months: -1) } } label: { Image(systemName: "chevron.left") }
                Button { withAnimation(.snappy) { month = month.adding(months: 1) } } label: { Image(systemName: "chevron.right") }
                    .disabled(month >= Date().startOfMonth)
            }
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showAdd) { ExpenseEditorSheet() }
        .sheet(item: $editing) { ExpenseEditorSheet(existing: $0) }
        .onAppear { if router.showAddExpense { router.showAddExpense = false; showAdd = true } }
        .onChange(of: router.showAddExpense) { _, v in if v { router.showAddExpense = false; showAdd = true } }
    }

    private var summarySection: some View {
        let isCurrent = month == Date().startOfMonth
        let cal = Calendar.current
        let daysInMonth = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let daysLeft = isCurrent ? max(1, daysInMonth - cal.component(.day, from: Date()) + 1) : 0
        let left = budget - spent
        return Section {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Spent").font(.subheadline).foregroundStyle(.secondary)
                    Text(Fmt.money(spent))
                        .font(.system(size: 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Gauge(value: min(spent, budget), in: 0...max(budget, 1)) { EmptyView() }
                    .gaugeStyle(.accessoryLinearCapacity)
                    .tint(spent > budget ? .red : (spent > budget * 0.8 ? .orange : .green))
                HStack {
                    Text(left >= 0 ? "\(Fmt.money(left)) left of \(Fmt.money(budget))" : "\(Fmt.money(-left)) over budget")
                        .foregroundStyle(left >= 0 ? Color.secondary : .red)
                    Spacer()
                    if isCurrent && left > 0 { Text("\(Fmt.money(left / Double(daysLeft))) / day").fontWeight(.medium) }
                }
                .font(.subheadline)
                if income > 0 {
                    Text("Received \(Fmt.money(income))").font(.subheadline).foregroundStyle(.green)
                }
            }
            .padding(.vertical, 6)
        }
    }

    private var categorySection: some View {
        var totals: [String: Double] = [:]
        for e in monthItems where !e.isIncome { totals[e.category, default: 0] += e.amount }
        let rows = totals.sorted { $0.value > $1.value }
        return Section {
            Chart(rows, id: \.key) { r in
                SectorMark(angle: .value("Amount", r.value), innerRadius: .ratio(0.64), angularInset: 1.5)
                    .foregroundStyle(Color(hex: MoneyCategory.colorHex(r.key)).gradient)
                    .cornerRadius(4)
                    .opacity(category == nil || category == r.key ? 1 : 0.25)
            }
            .frame(height: 170)
            .padding(.vertical, 6)
            ForEach(rows, id: \.key) { r in
                Button { withAnimation(.snappy) { category = category == r.key ? nil : r.key } } label: {
                    HStack(spacing: 12) {
                        IconTile(systemName: MoneyCategory.icon(r.key), color: Color(hex: MoneyCategory.colorHex(r.key)), size: 28)
                        Text(r.key).foregroundStyle(.primary)
                        Spacer()
                        Text(Fmt.money(r.value)).foregroundStyle(.secondary).monospacedDigit()
                        if category == r.key { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                    }
                }
                .tint(.primary)
            }
        } header: { Text("Categories") }
    }
}

struct ExpenseRow: View {
    let expense: Expense
    var body: some View {
        let cat = expense.isIncome ? "Income" : expense.category
        HStack(spacing: 12) {
            IconTile(systemName: MoneyCategory.icon(cat), color: Color(hex: MoneyCategory.colorHex(cat)), size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(expense.note.isEmpty ? cat : expense.note).foregroundStyle(.primary).lineLimit(1)
                Text("\(cat) · \(expense.method)").font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer()
            Text((expense.isIncome ? "+" : "") + Fmt.money(expense.amount))
                .monospacedDigit()
                .foregroundStyle(expense.isIncome ? Color.green : .primary)
        }
    }
}

struct ExpenseEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var existing: Expense? = nil

    @State private var amount = ""
    @State private var note = ""
    @State private var category = "Food"
    @State private var method = "UPI"
    @State private var date = Date()
    @State private var isIncome = false
    @State private var pasteMessage: String?
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("₹").font(.system(size: 34, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                        TextField("0", text: $amount)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .focused($amountFocused)
                    }
                    Picker("", selection: $isIncome) {
                        Text("Spent").tag(false)
                        Text("Received").tag(true)
                    }
                    .pickerStyle(.segmented)
                }
                if existing == nil {
                    Section {
                        Button { pasteSMS() } label: { Label("Paste Bank SMS", systemImage: "doc.on.clipboard") }
                        if let pasteMessage { Text(pasteMessage).font(.caption).foregroundStyle(.secondary) }
                    } footer: {
                        Text("Copy the debit SMS from Messages, then tap paste. Amount, merchant and category are filled in for you.")
                    }
                }
                Section {
                    TextField("What was it? (Swiggy, Uber…)", text: $note)
                    if !isIncome {
                        Picker("Category", selection: $category) {
                            ForEach(MoneyCategory.all, id: \.self) { c in Label(c, systemImage: MoneyCategory.icon(c)).tag(c) }
                        }
                    }
                    Picker("Paid with", selection: $method) {
                        Text("UPI").tag("UPI"); Text("Cash").tag("Cash"); Text("Card").tag("Card")
                    }
                    DatePicker("Date", selection: $date)
                }
                if let existing {
                    Section {
                        Button("Delete", role: .destructive) { context.delete(existing); try? context.save(); dismiss() }
                    }
                }
            }
            .navigationTitle(existing == nil ? "Add" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.bold().disabled(parsedAmount == nil) }
            }
            .onAppear {
                if let e = existing {
                    amount = Fmt.weight(e.amount); note = e.note; category = e.category
                    method = e.method; date = e.date; isIncome = e.isIncome
                } else {
                    amountFocused = true
                }
            }
            .onChange(of: note) { _, n in
                if existing == nil, !isIncome, n.count >= 3 {
                    let g = SMSParser.guessCategory(n)
                    if g != "Other" { category = g }
                }
            }
        }
    }

    private var parsedAmount: Double? {
        guard let v = Double(amount.replacingOccurrences(of: ",", with: "")), v > 0 else { return nil }
        return v
    }

    private func pasteSMS() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else { pasteMessage = "Clipboard is empty. Copy the SMS first."; return }
        guard let p = SMSParser.parse(text) else { pasteMessage = "Couldn't find an amount in that text."; return }
        amount = Fmt.weight(p.amount)
        isIncome = p.isIncome
        if !p.merchant.isEmpty { note = p.merchant }
        if !p.isIncome { category = p.category }
        method = p.method
        date = p.date
        pasteMessage = "Filled in from the SMS."
    }

    private func save() {
        guard let v = parsedAmount else { return }
        if let e = existing {
            e.amount = v; e.note = note; e.category = isIncome ? "Income" : category
            e.method = method; e.date = date; e.isIncome = isIncome
        } else {
            context.insert(Expense(amount: v, category: isIncome ? "Income" : category, method: method, note: note, date: date, isIncome: isIncome))
        }
        try? context.save()
        dismiss()
    }
}

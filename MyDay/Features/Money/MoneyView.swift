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
        ScrollView {
            VStack(spacing: 14) {
                monthSwitcher
                summaryCard
                if !monthItems.filter({ !$0.isIncome }).isEmpty { categoryCard }
                listCard
            }
            .padding(.horizontal)
            .padding(.bottom, 24)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Money")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus.circle.fill").font(.title3) }
            }
        }
        .sheet(isPresented: $showAdd) { ExpenseEditorSheet() }
        .sheet(item: $editing) { ExpenseEditorSheet(existing: $0) }
        .onAppear { if router.showAddExpense { router.showAddExpense = false; showAdd = true } }
        .onChange(of: router.showAddExpense) { _, v in if v { router.showAddExpense = false; showAdd = true } }
    }

    private var monthSwitcher: some View {
        HStack {
            Button { withAnimation(.snappy) { month = month.adding(months: -1) } } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(Fmt.monthYear.string(from: month)).font(.headline)
            Spacer()
            Button { withAnimation(.snappy) { month = month.adding(months: 1) } } label: { Image(systemName: "chevron.right") }
                .disabled(month >= Date().startOfMonth)
        }
        .padding(.horizontal, 6)
    }

    private var summaryCard: some View {
        let isCurrent = month == Date().startOfMonth
        let cal = Calendar.current
        let daysInMonth = cal.range(of: .day, in: .month, for: month)?.count ?? 30
        let daysLeft = isCurrent ? max(1, daysInMonth - cal.component(.day, from: Date()) + 1) : 0
        let left = budget - spent
        return Card {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Spent").font(.caption).foregroundStyle(.secondary)
                    Text(Fmt.money(spent)).font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                }
                Spacer()
                if income > 0 {
                    VStack(alignment: .trailing, spacing: 4) {
                        Text("Received").font(.caption).foregroundStyle(.secondary)
                        Text("+\(Fmt.money(income))").font(.headline.monospacedDigit()).foregroundStyle(Theme.good)
                    }
                }
            }
            ProgressView(value: min(spent, budget), total: max(budget, 1))
                .tint(spent > budget ? Theme.bad : (spent > budget * 0.8 ? Theme.warn : Theme.good))
                .scaleEffect(y: 1.6)
            HStack {
                Text(left >= 0 ? "\(Fmt.money(left)) left of \(Fmt.money(budget))" : "\(Fmt.money(-left)) over budget")
                    .foregroundStyle(left >= 0 ? Color.secondary : Theme.bad)
                Spacer()
                if isCurrent && left > 0 {
                    Text("\(Fmt.money(left / Double(daysLeft)))/day").fontWeight(.semibold)
                }
            }
            .font(.subheadline)
        }
    }

    private var categoryCard: some View {
        var totals: [String: Double] = [:]
        for e in monthItems where !e.isIncome { totals[e.category, default: 0] += e.amount }
        let rows = totals.sorted { $0.value > $1.value }
        return Card {
            SectionTitle(title: "By category", systemImage: "chart.pie")
            HStack(spacing: 18) {
                Chart(rows, id: \.key) { r in
                    SectorMark(angle: .value("Amount", r.value), innerRadius: .ratio(0.62), angularInset: 2)
                        .foregroundStyle(Color(hex: MoneyCategory.colorHex(r.key)))
                        .cornerRadius(4)
                        .opacity(category == nil || category == r.key ? 1 : 0.3)
                }
                .frame(width: 120, height: 120)
                VStack(alignment: .leading, spacing: 7) {
                    ForEach(rows.prefix(5), id: \.key) { r in
                        Button { withAnimation(.snappy) { category = category == r.key ? nil : r.key } } label: {
                            HStack(spacing: 8) {
                                Circle().fill(Color(hex: MoneyCategory.colorHex(r.key))).frame(width: 8, height: 8)
                                Text(r.key).font(.subheadline).lineLimit(1)
                                Spacer()
                                Text(Fmt.money(r.value)).font(.subheadline.monospacedDigit().weight(.medium))
                            }
                            .opacity(category == nil || category == r.key ? 1 : 0.4)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private var listCard: some View {
        let items = monthItems.filter { category == nil || $0.category == category }
        let grouped = Dictionary(grouping: items) { $0.date.startOfDay }.sorted { $0.key > $1.key }
        return VStack(spacing: 14) {
            if items.isEmpty {
                Card { EmptyStateView(systemImage: "indianrupeesign.circle", title: "No spending logged", message: "Tap + to add one, or paste a bank SMS to fill it in automatically.") }
            }
            ForEach(grouped, id: \.key) { entry in
                let day = entry.key
                let list = entry.value
                Card {
                    HStack {
                        Text(Fmt.relativeDay(day)).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(Fmt.money(list.filter { !$0.isIncome }.reduce(0) { $0 + $1.amount })).font(.subheadline).foregroundStyle(.secondary)
                    }
                    ForEach(list) { e in
                        Button { editing = e } label: { ExpenseRow(expense: e) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ExpenseRow: View {
    let expense: Expense
    var body: some View {
        let cat = expense.isIncome ? "Income" : expense.category
        let color = Color(hex: MoneyCategory.colorHex(cat))
        HStack(spacing: 12) {
            Image(systemName: MoneyCategory.icon(cat))
                .font(.subheadline)
                .foregroundStyle(color)
                .frame(width: 36, height: 36)
                .background(color.opacity(0.14), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text(expense.note.isEmpty ? cat : expense.note).font(.subheadline.weight(.medium)).lineLimit(1)
                Text("\(cat) · \(expense.method)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Text((expense.isIncome ? "+" : "") + Fmt.money(expense.amount))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(expense.isIncome ? Theme.good : .primary)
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
                        Button { pasteSMS() } label: { Label("Paste bank / UPI SMS", systemImage: "doc.on.clipboard") }
                        if let pasteMessage { Text(pasteMessage).font(.caption).foregroundStyle(.secondary) }
                    } footer: {
                        Text("Copy the debit SMS from Messages, then tap paste. Amount, merchant and category are filled in for you.")
                    }
                }
                Section {
                    TextField("What was it? (Swiggy, Uber…)", text: $note)
                    if !isIncome {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(MoneyCategory.all, id: \.self) { c in
                                    let col = Color(hex: MoneyCategory.colorHex(c))
                                    Button { category = c } label: {
                                        Label(c, systemImage: MoneyCategory.icon(c))
                                            .font(.caption.weight(.semibold))
                                            .padding(.horizontal, 10).padding(.vertical, 7)
                                            .foregroundStyle(category == c ? .white : col)
                                            .background(category == c ? col : col.opacity(0.12), in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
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
        pasteMessage = "Filled from SMS ✓"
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

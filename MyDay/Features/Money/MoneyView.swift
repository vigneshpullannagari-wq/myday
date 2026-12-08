import SwiftUI
import SwiftData
import Charts

// MARK: - Money tab

struct MoneyView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @Query(sort: \Budget.category) private var budgets: [Budget]
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0
    @AppStorage("money.setupDone") private var setupDone = false
    @State private var quickAdd = false
    @State private var newKind: TxKind?
    @State private var editing: Expense?
    @State private var showSetup = false
    @State private var router = AppRouter.shared

    private var now: Date { Date() }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    balanceCard
                    addButtons
                    monthCard
                    categoriesCard
                    recentCard
                    NavigationLink { BudgetsPlanView() } label: {
                        HStack(spacing: 14) {
                            Image(systemName: "chart.pie.fill").font(.title3).foregroundStyle(Tint.money)
                                .frame(width: 44, height: 44).background(Tint.money.opacity(0.12), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Budgets & Recurring").font(.headline)
                                Text("Category limits, pocket money, recharges").font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right").foregroundStyle(.tertiary)
                        }
                        .padding(16)
                        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal)
                .padding(.bottom, 30)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Money")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { showSetup = true } label: { Label("Edit Balances", systemImage: "slider.horizontal.3") }
                        NavigationLink { TransactionsView() } label: { Label("All Transactions", systemImage: "list.bullet") }
                    } label: { Image(systemName: "ellipsis") }
                }
            }
            .sheet(isPresented: $quickAdd) { QuickExpenseSheet() }
            .sheet(item: $newKind) { k in ExpenseEditorSheet(initialKind: k) }
            .sheet(item: $editing) { ExpenseEditorSheet(existing: $0) }
            .sheet(isPresented: $showSetup) { BalanceSetupSheet() }
            .onAppear {
                MoneyEngine.ensureAccounts(context)
                if !setupDone && !DemoData.isScreenshotMode { showSetup = true }
                if router.showAddExpense { router.showAddExpense = false; quickAdd = true }
            }
            .onChange(of: router.showAddExpense) { _, v in if v { router.showAddExpense = false; quickAdd = true } }
        }
    }

    // Balance card (looks like a bank card)
    private var balanceCard: some View {
        let total = MoneyEngine.total(accounts: accounts, transactions: transactions)
        return VStack(alignment: .leading, spacing: 18) {
            HStack {
                Text("Total balance").font(.subheadline.weight(.medium)).opacity(0.85)
                Spacer()
                Image(systemName: "indianrupeesign.circle.fill").font(.title2).opacity(0.85)
            }
            Text(Fmt.money(total))
                .font(.system(size: 44, weight: .bold, design: .rounded))
                .monospacedDigit()
                .contentTransition(.numericText())
                .lineLimit(1).minimumScaleFactor(0.6)
            HStack(spacing: 10) {
                ForEach(accounts) { a in
                    NavigationLink { AccountDetailView(account: a) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: a.icon)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(a.name).font(.caption).opacity(0.85)
                                Text(Fmt.money(MoneyEngine.balance(a, accounts: accounts, transactions: transactions)))
                                    .font(.subheadline.weight(.semibold)).monospacedDigit()
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(20)
        .background {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .fill(LinearGradient(colors: [Tint.money, Color(red: 0.42, green: 0.30, blue: 0.90)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .overlay(alignment: .topTrailing) {
                    Circle().fill(.white.opacity(0.10)).frame(width: 180).offset(x: 70, y: -80)
                }
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .shadow(color: Tint.money.opacity(0.3), radius: 16, y: 8)
        .padding(.top, 4)
    }

    private var addButtons: some View {
        HStack(spacing: 12) {
            Button { quickAdd = true } label: {
                Label("Add Expense", systemImage: "plus").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
            }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(Tint.money)
            Button { newKind = .income } label: { Image(systemName: "arrow.down.left").font(.headline).padding(.vertical, 8) }
                .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large).tint(.green)
            Button { newKind = .transfer } label: { Image(systemName: "arrow.left.arrow.right").font(.headline).padding(.vertical, 8) }
                .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large).tint(Tint.money)
        }
    }

    private var monthCard: some View {
        let spent = MoneyEngine.spent(in: now, transactions)
        let received = MoneyEngine.received(in: now, transactions)
        let cal = Calendar.current
        let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let daysLeft = max(1, daysInMonth - cal.component(.day, from: now) + 1)
        let left = monthlyBudget - spent
        let tint: Color = spent > monthlyBudget ? .red : Tint.money
        return TintCard(tint: tint) {
            CardHeader(title: now.formatted(.dateTime.month(.wide)), icon: "calendar", tint: tint, trailing: received > 0 ? "+\(Fmt.money(received)) in" : nil)
            HStack(spacing: 20) {
                ZStack {
                    GradientRing(progress: spent / max(monthlyBudget, 1), tint: tint, lineWidth: 13)
                    VStack(spacing: 0) {
                        Text("\(Int(min(999, spent / max(monthlyBudget, 1) * 100)))%").font(.system(.title2, design: .rounded).weight(.bold))
                        Text("of budget").font(.caption2).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 110, height: 110)
                VStack(alignment: .leading, spacing: 10) {
                    big("Spent", Fmt.money(spent))
                    big(left >= 0 ? "Left" : "Over", Fmt.money(abs(left)), color: left >= 0 ? .primary : .red)
                    big("Per day", Fmt.money(max(0, left) / Double(daysLeft)), color: Tint.money)
                }
            }
        }
    }

    private func big(_ label: String, _ value: String, color: Color = .primary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(label).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(.headline, design: .rounded)).monospacedDigit().foregroundStyle(color)
        }
    }

    @ViewBuilder
    private var categoriesCard: some View {
        let rows = categoryTotals()
        if !rows.isEmpty {
            let maxV = rows.first?.value ?? 1
            TintCard {
                CardHeader(title: "Where It Went", icon: "chart.bar.fill", tint: Tint.money)
                ForEach(rows.prefix(6), id: \.key) { r in
                    let limit = budgets.first { $0.category == r.key }?.limit
                    NavigationLink { TransactionsView(category: r.key) } label: {
                        HStack(spacing: 12) {
                            Image(systemName: MoneyCategory.icon(r.key)).font(.subheadline).foregroundStyle(Color(hex: MoneyCategory.colorHex(r.key)))
                                .frame(width: 32, height: 32)
                                .background(Color(hex: MoneyCategory.colorHex(r.key)).opacity(0.14), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    Text(r.key).font(.subheadline.weight(.medium))
                                    Spacer()
                                    Text(limit.map { "\(Fmt.money(r.value)) / \(Fmt.money($0))" } ?? Fmt.money(r.value))
                                        .font(.subheadline).monospacedDigit()
                                        .foregroundStyle(limit.map { r.value > $0 ? Color.red : .secondary } ?? .secondary)
                                }
                                GeometryReader { g in
                                    ZStack(alignment: .leading) {
                                        Capsule().fill(Color(.tertiarySystemFill))
                                        Capsule().fill(Color(hex: MoneyCategory.colorHex(r.key)).gradient)
                                            .frame(width: max(6, g.size.width * min(1, r.value / (limit ?? maxV))))
                                    }
                                }
                                .frame(height: 7)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var recentCard: some View {
        TintCard {
            HStack {
                CardHeader(title: "Recent", icon: "clock.fill", tint: Tint.money)
                NavigationLink("See All") { TransactionsView() }.font(.subheadline)
            }
            if transactions.isEmpty {
                Text("No transactions yet. Tap Add Expense, or type \"250 swiggy\" on Today.").font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(transactions.prefix(6)) { t in
                Button { editing = t } label: { TransactionRow(transaction: t, accounts: accounts) }
                    .buttonStyle(.plain)
                    .contextMenu { Button("Delete", systemImage: "trash", role: .destructive) { context.delete(t); try? context.save() } }
            }
        }
    }

    private func categoryTotals() -> [(key: String, value: Double)] {
        let start = now.startOfMonth
        var totals: [String: Double] = [:]
        for t in transactions where t.isSpend && t.date >= start { totals[t.category, default: 0] += t.amount }
        return totals.sorted { $0.value > $1.value }
    }
}

// MARK: - Budgets & recurring page

struct BudgetsPlanView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \Budget.category) private var budgets: [Budget]
    @Query(sort: \RecurringItem.dayOfMonth) private var recurring: [RecurringItem]
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0
    @State private var editingBudget: Budget?
    @State private var addBudget = false
    @State private var editingRecurring: RecurringItem?
    @State private var addRecurring = false

    var body: some View {
        List {
            Section {
                Stepper(value: $monthlyBudget, in: 500...200_000, step: 500) {
                    LabeledContent("Monthly budget", value: Fmt.money(monthlyBudget))
                }
            } footer: { Text("Your overall spending limit for the month.") }
            Section("Category Budgets") {
                ForEach(budgets) { b in
                    let used = MoneyEngine.spent(in: Date(), transactions, category: b.category)
                    Button { editingBudget = b } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Label(b.category, systemImage: MoneyCategory.icon(b.category))
                                Spacer()
                                Text("\(Fmt.money(used)) / \(Fmt.money(b.limit))").monospacedDigit().foregroundStyle(used > b.limit ? .red : .secondary)
                            }
                            Gauge(value: min(used, b.limit), in: 0...max(b.limit, 1)) { EmptyView() }
                                .gaugeStyle(.accessoryLinearCapacity).tint(used > b.limit ? .red : Tint.money)
                        }
                        .padding(.vertical, 4)
                    }
                    .tint(.primary)
                    .swipeActions { Button(role: .destructive) { context.delete(b); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                }
                Button { addBudget = true } label: { Label("Add Category Budget", systemImage: "plus.circle.fill") }
            }
            Section {
                ForEach(recurring) { r in
                    Button { editingRecurring = r } label: {
                        HStack {
                            Label(r.title, systemImage: r.isIncome ? "arrow.down.left" : MoneyCategory.icon(r.category))
                            Spacer()
                            Text((r.isIncome ? "+" : "") + Fmt.money(r.amount)).monospacedDigit().foregroundStyle(r.isIncome ? .green : .secondary)
                        }
                    }
                    .tint(.primary)
                    .swipeActions { Button(role: .destructive) { context.delete(r); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                }
                Button { addRecurring = true } label: { Label("Add Recurring", systemImage: "plus.circle.fill") }
            } header: { Text("Recurring") } footer: { Text("Added automatically each month on the day you choose.") }
        }
        .navigationTitle("Budgets & Recurring")
        .sheet(item: $editingBudget) { BudgetEditorSheet(existing: $0) }
        .sheet(isPresented: $addBudget) { BudgetEditorSheet() }
        .sheet(item: $editingRecurring) { RecurringEditorSheet(existing: $0) }
        .sheet(isPresented: $addRecurring) { RecurringEditorSheet() }
    }
}

// MARK: - Quick expense (big keypad + category grid)

struct QuickExpenseSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @State private var amount = ""
    @State private var category = "Food"
    @State private var accountID: UUID?
    @State private var note = ""
    @State private var saved = 0

    private let cats = ["Food", "Transport", "Shopping", "Entertainment", "Bills", "Health", "Education", "Other"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("₹" + (amount.isEmpty ? "0" : amount))
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(.numericText())
                    .foregroundStyle(amount.isEmpty ? .tertiary : .primary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 4), spacing: 10) {
                    ForEach(cats, id: \.self) { c in
                        let col = Color(hex: MoneyCategory.colorHex(c))
                        Button { withAnimation(.snappy) { category = c } } label: {
                            VStack(spacing: 5) {
                                Image(systemName: MoneyCategory.icon(c)).font(.title3)
                                    .foregroundStyle(category == c ? .white : col)
                                    .frame(width: 48, height: 48)
                                    .background(category == c ? col : col.opacity(0.13), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
                                Text(c).font(.caption2).foregroundStyle(category == c ? .primary : .secondary).lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal)

                HStack(spacing: 10) {
                    Picker("Account", selection: $accountID) {
                        ForEach(accounts) { a in Text(a.name).tag(Optional(a.id)) }
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 150)
                    TextField("Note (optional)", text: $note)
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .background(Color(.tertiarySystemFill), in: Capsule())
                }
                .padding(.horizontal)

                keypad

                Button { save() } label: {
                    Text("Save").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(Tint.money)
                .disabled(Double(amount) == nil || Double(amount) == 0)
                .padding(.horizontal)
            }
            .padding(.bottom, 8)
            .navigationTitle("Add Expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
            .onAppear {
                MoneyEngine.ensureAccounts(context)
                accountID = MoneyEngine.defaultAccountID(MoneyEngine.accounts(context))
            }
            .onChange(of: note) { _, n in
                if n.count >= 3 { let g = SMSParser.guessCategory(n); if g != "Other" { category = g } }
            }
            .sensoryFeedback(.success, trigger: saved)
        }
        .presentationDetents([.large])
    }

    private var keypad: some View {
        let keys = ["1", "2", "3", "4", "5", "6", "7", "8", "9", ".", "0", "⌫"]
        return LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
            ForEach(keys, id: \.self) { k in
                Button { press(k) } label: {
                    Group {
                        if k == "⌫" { Image(systemName: "delete.left") } else { Text(k) }
                    }
                    .font(.system(size: 26, weight: .medium, design: .rounded))
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal)
        .sensoryFeedback(.selection, trigger: amount)
    }

    private func press(_ k: String) {
        withAnimation(.snappy(duration: 0.15)) {
            if k == "⌫" { if !amount.isEmpty { amount.removeLast() }; return }
            if k == "." { if amount.contains(".") { return }; amount += amount.isEmpty ? "0." : "." ; return }
            if let dot = amount.firstIndex(of: "."), amount.distance(from: dot, to: amount.endIndex) > 2 { return }
            if amount.count >= 8 { return }
            if amount == "0" { amount = k } else { amount += k }
        }
    }

    private func save() {
        guard let v = Double(amount), v > 0 else { return }
        let isCash = accounts.first { $0.id == accountID }?.type == "cash"
        context.insert(Expense(amount: v, category: category, method: isCash ? "Cash" : "UPI", note: note, accountID: accountID))
        try? context.save()
        saved += 1
        dismiss()
    }
}

enum TxKind: String, Identifiable, CaseIterable {
    case expense = "Expense", income = "Income", transfer = "Transfer"
    var id: String { rawValue }
}

// MARK: - Rows

struct TransactionRow: View {
    let transaction: Expense
    let accounts: [MoneyAccount]

    var body: some View {
        let t = transaction
        let cat = t.isTransfer ? "Transfer" : (t.isIncome ? "Income" : t.category)
        let color: Color = t.isTransfer ? .blue : Color(hex: MoneyCategory.colorHex(cat))
        let icon = t.isTransfer ? "arrow.left.arrow.right" : MoneyCategory.icon(cat)
        HStack(spacing: 12) {
            IconTile(systemName: icon, color: color, size: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(t.note.isEmpty ? cat : t.note).lineLimit(1)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            Spacer()
            Text((t.isIncome ? "+" : (t.isTransfer ? "" : "−")) + Fmt.money(t.amount))
                .monospacedDigit()
                .foregroundStyle(t.isIncome ? Color.green : (t.isTransfer ? .secondary : .primary))
        }
    }

    private var subtitle: String {
        let t = transaction
        let from = name(MoneyEngine.account(of: t, accounts: accounts))
        if t.isTransfer { return "\(from) → \(name(t.toAccountID)) · \(Fmt.relativeDay(t.date))" }
        return "\(t.isIncome ? "Income" : t.category) · \(from) · \(Fmt.relativeDay(t.date))"
    }

    private func name(_ id: UUID?) -> String { accounts.first { $0.id == id }?.name ?? "Bank" }
}

// MARK: - All transactions

struct TransactionsView: View {
    var category: String? = nil
    var accountID: UUID? = nil
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @State private var search = ""
    @State private var editing: Expense?

    var body: some View {
        let filtered = transactions.filter { t in
            (category == nil || t.category == category) &&
            (accountID == nil || MoneyEngine.account(of: t, accounts: accounts) == accountID || t.toAccountID == accountID) &&
            (search.isEmpty || t.note.localizedCaseInsensitiveContains(search) || t.category.localizedCaseInsensitiveContains(search))
        }
        let months = Dictionary(grouping: filtered) { $0.date.startOfMonth }.sorted { $0.key > $1.key }
        List {
            if filtered.isEmpty {
                ContentUnavailableView.search(text: search)
            }
            ForEach(months, id: \.key) { entry in
                Section {
                    ForEach(entry.value) { t in
                        Button { editing = t } label: { TransactionRow(transaction: t, accounts: accounts) }.tint(.primary)
                            .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                } header: {
                    HStack {
                        Text(entry.key.formatted(.dateTime.month(.wide).year()))
                        Spacer()
                        Text("−" + Fmt.money(entry.value.filter(\.isSpend).reduce(0) { $0 + $1.amount })).monospacedDigit()
                    }
                }
            }
        }
        .searchable(text: $search, prompt: "Search transactions")
        .navigationTitle(category ?? "Transactions")
        .sheet(item: $editing) { ExpenseEditorSheet(existing: $0) }
    }
}

// MARK: - Account detail

struct AccountDetailView: View {
    @Environment(\.modelContext) private var context
    @Bindable var account: MoneyAccount
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @State private var correcting = false
    @State private var newBalance = ""

    var body: some View {
        let balance = MoneyEngine.balance(account, accounts: accounts, transactions: transactions)
        let mine = transactions.filter { MoneyEngine.account(of: $0, accounts: accounts) == account.id || $0.toAccountID == account.id }
        List {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Balance").font(.subheadline).foregroundStyle(.secondary)
                    Text(Fmt.money(balance)).font(.system(size: 40, weight: .bold, design: .rounded)).monospacedDigit()
                }
                .padding(.vertical, 6)
                Button("Correct Balance") { newBalance = Fmt.weight(balance); correcting = true }
            } footer: {
                Text("If the number doesn't match your bank app, correct it here. Past transactions stay as they are.")
            }
            Section("Transactions") {
                if mine.isEmpty { Text("None yet").foregroundStyle(.secondary) }
                ForEach(mine.prefix(50)) { t in TransactionRow(transaction: t, accounts: accounts) }
            }
        }
        .navigationTitle(account.name)
        .alert("Correct \(account.name) balance", isPresented: $correcting) {
            TextField("Amount", text: $newBalance).keyboardType(.decimalPad)
            Button("Save") {
                if let v = Double(newBalance.replacingOccurrences(of: ",", with: "")) {
                    MoneyEngine.setBalance(account, to: v, accounts: accounts, transactions: transactions)
                    try? context.save()
                }
            }
            Button("Cancel", role: .cancel) {}
        }
    }
}

// MARK: - First-run balance setup

struct BalanceSetupSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @AppStorage("money.setupDone") private var setupDone = false
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0
    @State private var values: [UUID: String] = [:]
    @State private var budgetText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    ForEach(accounts) { a in
                        HStack(spacing: 12) {
                            IconTile(systemName: a.icon, color: a.type == "cash" ? .green : .blue)
                            Text(a.name)
                            Spacer()
                            Text("₹").foregroundStyle(.secondary)
                            TextField("0", text: Binding(get: { values[a.id] ?? "" }, set: { values[a.id] = $0 }))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(width: 120)
                        }
                    }
                } header: { Text("How much do you have right now?") } footer: {
                    Text("Check your bank app and wallet. After this, every expense and income you log updates these automatically.")
                }
                Section("Monthly spending budget") {
                    HStack {
                        Text("₹").foregroundStyle(.secondary)
                        TextField("8000", text: $budgetText).keyboardType(.numberPad)
                    }
                }
            }
            .navigationTitle("Your Balances")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Later") { setupDone = true; dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold) }
            }
            .onAppear {
                MoneyEngine.ensureAccounts(context)
                for a in accounts { values[a.id] = Fmt.weight(MoneyEngine.balance(a, accounts: accounts, transactions: transactions)) }
                budgetText = Fmt.weight(monthlyBudget)
            }
        }
    }

    private func save() {
        for a in accounts {
            if let s = values[a.id], let v = Double(s.replacingOccurrences(of: ",", with: "")) {
                MoneyEngine.setBalance(a, to: v, accounts: accounts, transactions: transactions)
            }
        }
        if let b = Double(budgetText), b > 0 { monthlyBudget = b }
        try? context.save()
        setupDone = true
        dismiss()
    }
}

// MARK: - Budget editor

struct BudgetEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    var existing: Budget? = nil
    @State private var category = "Food"
    @State private var limit = ""

    var body: some View {
        NavigationStack {
            Form {
                Picker("Category", selection: $category) {
                    ForEach(MoneyCategory.all, id: \.self) { c in Label(c, systemImage: MoneyCategory.icon(c)).tag(c) }
                }
                HStack {
                    Text("Monthly limit")
                    Spacer()
                    Text("₹").foregroundStyle(.secondary)
                    TextField("3000", text: $limit).keyboardType(.numberPad).multilineTextAlignment(.trailing).frame(width: 100)
                }
                if let existing {
                    Button("Delete Budget", role: .destructive) { context.delete(existing); try? context.save(); dismiss() }
                }
            }
            .navigationTitle(existing == nil ? "New Budget" : "Edit Budget")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        guard let v = Double(limit), v > 0 else { return }
                        if let e = existing { e.category = category; e.limit = v } else { context.insert(Budget(category: category, limit: v)) }
                        try? context.save(); dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(Double(limit) == nil)
                }
            }
            .onAppear { if let e = existing { category = e.category; limit = Fmt.weight(e.limit) } }
        }
        .presentationDetents([.medium])
    }
}

// MARK: - Recurring editor

struct RecurringEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    var existing: RecurringItem? = nil
    @State private var title = ""
    @State private var amount = ""
    @State private var isIncome = false
    @State private var category = "Bills"
    @State private var day = 1
    @State private var accountID: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Picker("", selection: $isIncome) { Text("Money out").tag(false); Text("Money in").tag(true) }
                    .pickerStyle(.segmented)
                Section {
                    TextField(isIncome ? "Pocket money" : "Phone recharge", text: $title)
                    HStack { Text("₹").foregroundStyle(.secondary); TextField("Amount", text: $amount).keyboardType(.decimalPad) }
                    if !isIncome {
                        Picker("Category", selection: $category) {
                            ForEach(MoneyCategory.all, id: \.self) { c in Label(c, systemImage: MoneyCategory.icon(c)).tag(c) }
                        }
                    }
                    Picker("Account", selection: $accountID) {
                        ForEach(accounts) { a in Text(a.name).tag(Optional(a.id)) }
                    }
                    Stepper("Day of month: \(day)", value: $day, in: 1...31)
                }
                if let existing {
                    Button("Delete", role: .destructive) { context.delete(existing); try? context.save(); dismiss() }
                }
            }
            .navigationTitle(existing == nil ? "New Recurring" : "Edit Recurring")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }.fontWeight(.semibold)
                        .disabled(title.trimmingCharacters(in: .whitespaces).isEmpty || Double(amount) == nil)
                }
            }
            .onAppear {
                if let e = existing {
                    title = e.title; amount = Fmt.weight(e.amount); isIncome = e.isIncome
                    category = e.category; day = e.dayOfMonth; accountID = e.accountID
                } else {
                    accountID = MoneyEngine.defaultAccountID(accounts)
                    day = Calendar.current.component(.day, from: Date())
                }
            }
        }
    }

    private func save() {
        guard let v = Double(amount) else { return }
        if let e = existing {
            e.title = title; e.amount = v; e.isIncome = isIncome; e.category = category; e.dayOfMonth = day; e.accountID = accountID
        } else {
            let r = RecurringItem(title: title, amount: v, category: category, isIncome: isIncome, accountID: accountID, dayOfMonth: day)
            // Don't post this month retroactively unless today is the day or later and user expects it.
            if Calendar.current.component(.day, from: Date()) > day { r.lastApplied = Date() }
            context.insert(r)
        }
        try? context.save()
        MoneyEngine.applyRecurring(context)
        dismiss()
    }
}

// MARK: - Transaction editor

struct ExpenseEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    var existing: Expense? = nil
    var initialKind: TxKind = .expense

    @State private var kind: TxKind = .expense
    @State private var amount = ""
    @State private var note = ""
    @State private var category = "Food"
    @State private var accountID: UUID?
    @State private var toAccountID: UUID?
    @State private var date = Date()
    @State private var pasteMessage: String?
    @FocusState private var amountFocused: Bool

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(TxKind.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                }
                Section {
                    HStack(alignment: .firstTextBaseline) {
                        Text("₹").font(.system(size: 36, weight: .bold, design: .rounded)).foregroundStyle(.secondary)
                        TextField("0", text: $amount)
                            .keyboardType(.decimalPad)
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                            .focused($amountFocused)
                    }
                    TextField(kind == .income ? "From (pocket money, refund…)" : (kind == .transfer ? "Note (ATM withdrawal…)" : "What was it? (Swiggy, Uber…)"), text: $note)
                }
                Section {
                    if kind == .expense {
                        Picker("Category", selection: $category) {
                            ForEach(MoneyCategory.all, id: \.self) { c in Label(c, systemImage: MoneyCategory.icon(c)).tag(c) }
                        }
                    }
                    Picker(kind == .transfer ? "From" : (kind == .income ? "Into" : "Paid from"), selection: $accountID) {
                        ForEach(accounts) { a in Label(a.name, systemImage: a.icon).tag(Optional(a.id)) }
                    }
                    if kind == .transfer {
                        Picker("To", selection: $toAccountID) {
                            ForEach(accounts) { a in Label(a.name, systemImage: a.icon).tag(Optional(a.id)) }
                        }
                    }
                    DatePicker("Date", selection: $date)
                }
                if existing == nil && kind != .transfer {
                    Section {
                        Button { pasteSMS() } label: { Label("Fill From Bank SMS", systemImage: "doc.on.clipboard") }
                        if let pasteMessage { Text(pasteMessage).font(.footnote).foregroundStyle(.secondary) }
                    } footer: { Text("Copy the bank SMS in Messages first.") }
                }
                if let existing {
                    Section { Button("Delete Transaction", role: .destructive) { context.delete(existing); try? context.save(); dismiss() } }
                }
            }
            .navigationTitle(existing == nil ? "New \(kind.rawValue)" : "Edit")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.fontWeight(.semibold).disabled(!canSave) }
            }
            .onAppear(perform: load)
            .onChange(of: note) { _, n in
                if existing == nil, kind == .expense, n.count >= 3 {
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
    private var canSave: Bool {
        parsedAmount != nil && (kind != .transfer || (toAccountID != nil && toAccountID != accountID))
    }

    private func load() {
        MoneyEngine.ensureAccounts(context)
        let accs = MoneyEngine.accounts(context)
        if let e = existing {
            kind = e.isTransfer ? .transfer : (e.isIncome ? .income : .expense)
            amount = Fmt.weight(e.amount); note = e.note; category = e.isIncome ? "Food" : e.category
            accountID = MoneyEngine.account(of: e, accounts: accs); toAccountID = e.toAccountID; date = e.date
        } else {
            kind = initialKind
            accountID = MoneyEngine.defaultAccountID(accs)
            toAccountID = accs.first { $0.id != accountID }?.id
            amountFocused = true
        }
    }

    private func pasteSMS() {
        guard let text = UIPasteboard.general.string, !text.isEmpty else { pasteMessage = "Clipboard is empty."; return }
        guard let p = SMSParser.parse(text) else { pasteMessage = "Couldn't find an amount in that text."; return }
        amount = Fmt.weight(p.amount)
        kind = p.isIncome ? .income : .expense
        if !p.merchant.isEmpty { note = p.merchant }
        if !p.isIncome { category = p.category }
        date = p.date
        if p.method == "Cash", let cash = accounts.first(where: { $0.type == "cash" }) { accountID = cash.id }
        pasteMessage = "Filled in from the SMS."
    }

    private func save() {
        guard let v = parsedAmount else { return }
        let isIncome = kind == .income
        let cat = kind == .transfer ? "Transfer" : (isIncome ? "Income" : category)
        let method = accounts.first { $0.id == accountID }?.type == "cash" ? "Cash" : "UPI"
        if let e = existing {
            e.amount = v; e.note = note; e.category = cat; e.isIncome = isIncome; e.kind = kind == .transfer ? "transfer" : (isIncome ? "income" : "expense")
            e.accountID = accountID; e.toAccountID = kind == .transfer ? toAccountID : nil; e.date = date; e.method = method
        } else {
            context.insert(Expense(amount: v, category: cat, method: method, note: note, date: date, isIncome: isIncome,
                                   kind: kind == .transfer ? "transfer" : nil, accountID: accountID, toAccountID: kind == .transfer ? toAccountID : nil))
        }
        try? context.save()
        dismiss()
    }
}

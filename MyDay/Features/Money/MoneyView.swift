import SwiftUI
import SwiftData
import Charts

// MARK: - Money tab

struct MoneyView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Expense.date, order: .reverse) private var transactions: [Expense]
    @Query(sort: \MoneyAccount.order) private var accounts: [MoneyAccount]
    @Query(sort: \Budget.category) private var budgets: [Budget]
    @Query(sort: \RecurringItem.dayOfMonth) private var recurring: [RecurringItem]
    @AppStorage(Prefs.monthlyBudget) private var monthlyBudget = 8000.0
    @AppStorage("money.setupDone") private var setupDone = false
    @State private var newKind: TxKind?
    @State private var editing: Expense?
    @State private var showSetup = false
    @State private var editingBudget: Budget?
    @State private var addBudget = false
    @State private var editingRecurring: RecurringItem?
    @State private var addRecurring = false
    @State private var router = AppRouter.shared

    private var now: Date { Date() }

    var body: some View {
        let total = MoneyEngine.total(accounts: accounts, transactions: transactions)
        let spent = MoneyEngine.spent(in: now, transactions)
        let received = MoneyEngine.received(in: now, transactions)
        NavigationStack {
            List {
                // Balance first
                Section {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Total balance").font(.subheadline).foregroundStyle(.secondary)
                        Text(Fmt.money(total))
                            .font(.system(size: 46, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                            .foregroundStyle(total < 0 ? .red : .primary)
                            .minimumScaleFactor(0.6)
                            .lineLimit(1)
                        HStack(spacing: 14) {
                            Label("\(Fmt.money(spent)) spent", systemImage: "arrow.up.right")
                            Label("\(Fmt.money(received)) in", systemImage: "arrow.down.left")
                        }
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        Text("in \(now.formatted(.dateTime.month(.wide)))").font(.caption).foregroundStyle(.tertiary)
                    }
                    .padding(.vertical, 6)

                    HStack(spacing: 10) {
                        actionButton("Expense", "minus", .red) { newKind = .expense }
                        actionButton("Income", "plus", .green) { newKind = .income }
                        actionButton("Transfer", "arrow.left.arrow.right", .blue) { newKind = .transfer }
                    }
                    .listRowInsets(EdgeInsets(top: 8, leading: 12, bottom: 12, trailing: 12))
                }

                // Accounts
                Section("Accounts") {
                    ForEach(accounts) { a in
                        NavigationLink { AccountDetailView(account: a) } label: {
                            HStack(spacing: 12) {
                                IconTile(systemName: a.icon, color: a.type == "cash" ? .green : .blue)
                                Text(a.name)
                                Spacer()
                                Text(Fmt.money(MoneyEngine.balance(a, accounts: accounts, transactions: transactions)))
                                    .monospacedDigit().foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // This month
                Section {
                    monthOverview(spent: spent, received: received)
                } header: {
                    Text("This Month")
                }

                // Budgets
                Section {
                    ForEach(budgets) { b in
                        Button { editingBudget = b } label: { budgetRow(b) }.tint(.primary)
                            .swipeActions { Button(role: .destructive) { context.delete(b); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                    Button { addBudget = true } label: { Label("Add Category Budget", systemImage: "plus.circle.fill") }
                } header: {
                    Text("Budgets")
                } footer: {
                    if budgets.isEmpty { Text("Set a monthly limit for categories like Food or Shopping to see how much is left.") }
                }

                // Spending by category
                categorySection

                // Recurring
                Section {
                    ForEach(recurring) { r in
                        Button { editingRecurring = r } label: {
                            HStack(spacing: 12) {
                                IconTile(systemName: r.isIncome ? "arrow.down.left" : MoneyCategory.icon(r.category), color: r.isIncome ? .green : Color(hex: MoneyCategory.colorHex(r.category)), size: 28)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(r.title)
                                    Text("Every month on the \(ordinal(r.dayOfMonth))").font(.subheadline).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text((r.isIncome ? "+" : "") + Fmt.money(r.amount)).monospacedDigit().foregroundStyle(r.isIncome ? .green : .secondary)
                            }
                        }
                        .tint(.primary)
                        .swipeActions { Button(role: .destructive) { context.delete(r); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                    Button { addRecurring = true } label: { Label("Add Recurring", systemImage: "plus.circle.fill") }
                } header: { Text("Recurring") } footer: {
                    if recurring.isEmpty { Text("Pocket money, phone recharge, subscriptions. Added automatically each month.") }
                }

                // Recent
                Section {
                    if transactions.isEmpty {
                        Text("No transactions yet").foregroundStyle(.secondary)
                    }
                    ForEach(transactions.prefix(8)) { t in
                        Button { editing = t } label: { TransactionRow(transaction: t, accounts: accounts) }.tint(.primary)
                            .swipeActions { Button(role: .destructive) { context.delete(t); try? context.save() } label: { Label("Delete", systemImage: "trash") } }
                    }
                    if transactions.count > 8 {
                        NavigationLink("All Transactions") { TransactionsView() }.foregroundStyle(Color.accentColor)
                    }
                } header: { Text("Recent") }
            }
            .listSectionSpacing(24)
            .navigationTitle("Money")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button { newKind = .expense } label: { Label("Expense", systemImage: "minus.circle") }
                        Button { newKind = .income } label: { Label("Income", systemImage: "plus.circle") }
                        Button { newKind = .transfer } label: { Label("Transfer", systemImage: "arrow.left.arrow.right") }
                        Divider()
                        Button { showSetup = true } label: { Label("Edit Balances", systemImage: "slider.horizontal.3") }
                    } label: { Image(systemName: "plus") }
                }
            }
            .sheet(item: $newKind) { k in ExpenseEditorSheet(initialKind: k) }
            .sheet(item: $editing) { ExpenseEditorSheet(existing: $0) }
            .sheet(isPresented: $showSetup) { BalanceSetupSheet() }
            .sheet(item: $editingBudget) { BudgetEditorSheet(existing: $0) }
            .sheet(isPresented: $addBudget) { BudgetEditorSheet() }
            .sheet(item: $editingRecurring) { RecurringEditorSheet(existing: $0) }
            .sheet(isPresented: $addRecurring) { RecurringEditorSheet() }
            .onAppear {
                MoneyEngine.ensureAccounts(context)
                if !setupDone && !DemoData.isScreenshotMode { showSetup = true }
                if router.showAddExpense { router.showAddExpense = false; newKind = .expense }
            }
            .onChange(of: router.showAddExpense) { _, v in if v { router.showAddExpense = false; newKind = .expense } }
        }
    }

    private func actionButton(_ title: String, _ icon: String, _ color: Color, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.accent)
                    .frame(width: 46, height: 46)
                    .background(Theme.accent.opacity(0.10), in: Circle())
                Text(title).font(.caption.weight(.medium)).foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderless)
    }

    @ViewBuilder
    private func monthOverview(spent: Double, received: Double) -> some View {
        let cal = Calendar.current
        let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 30
        let day = cal.component(.day, from: now)
        let daysLeft = max(1, daysInMonth - day + 1)
        let left = monthlyBudget - spent
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Monthly budget").foregroundStyle(.secondary)
                Spacer()
                Text("\(Fmt.money(spent)) of \(Fmt.money(monthlyBudget))").monospacedDigit()
            }
            .font(.subheadline)
            Gauge(value: min(spent, monthlyBudget), in: 0...max(monthlyBudget, 1)) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(spent > monthlyBudget ? .red : (spent > monthlyBudget * Double(day) / Double(daysInMonth) ? .orange : .green))
        }
        .padding(.vertical, 4)
        LabeledContent("Left to spend", value: left >= 0 ? Fmt.money(left) : "Over by \(Fmt.money(-left))")
        LabeledContent("Per day for \(daysLeft) days", value: Fmt.money(max(0, left) / Double(daysLeft)))
        LabeledContent("Average per day so far", value: Fmt.money(spent / Double(max(day, 1))))
        LabeledContent("Net this month", value: (received - spent >= 0 ? "+" : "−") + Fmt.money(abs(received - spent)))
    }

    private func budgetRow(_ b: Budget) -> some View {
        let used = MoneyEngine.spent(in: now, transactions, category: b.category)
        let color = Color(hex: MoneyCategory.colorHex(b.category))
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                IconTile(systemName: MoneyCategory.icon(b.category), color: color, size: 26)
                Text(b.category)
                Spacer()
                Text(used > b.limit ? "Over by \(Fmt.money(used - b.limit))" : "\(Fmt.money(b.limit - used)) left")
                    .font(.subheadline)
                    .foregroundStyle(used > b.limit ? .red : .secondary)
                    .monospacedDigit()
            }
            Gauge(value: min(used, b.limit), in: 0...max(b.limit, 1)) { EmptyView() }
                .gaugeStyle(.accessoryLinearCapacity)
                .tint(used > b.limit ? .red : color)
            Text("\(Fmt.money(used)) of \(Fmt.money(b.limit))").font(.caption).foregroundStyle(.secondary).monospacedDigit()
        }
        .padding(.vertical, 4)
    }

    @ViewBuilder
    private var categorySection: some View {
        let rows = categoryTotals()
        if !rows.isEmpty {
            Section("Where It Went") {
                Chart(rows, id: \.key) { r in
                    SectorMark(angle: .value("Amount", r.value), innerRadius: .ratio(0.62), angularInset: 1.5)
                        .foregroundStyle(Color(hex: MoneyCategory.colorHex(r.key)).gradient)
                        .cornerRadius(4)
                }
                .frame(height: 160)
                .padding(.vertical, 6)
                ForEach(rows, id: \.key) { r in
                    NavigationLink { TransactionsView(category: r.key) } label: {
                        HStack(spacing: 12) {
                            IconTile(systemName: MoneyCategory.icon(r.key), color: Color(hex: MoneyCategory.colorHex(r.key)), size: 28)
                            Text(r.key)
                            Spacer()
                            Text(Fmt.money(r.value)).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func categoryTotals() -> [(key: String, value: Double)] {
        let start = now.startOfMonth
        var totals: [String: Double] = [:]
        for t in transactions where t.isSpend && t.date >= start { totals[t.category, default: 0] += t.amount }
        return totals.sorted { $0.value > $1.value }
    }

    private func ordinal(_ n: Int) -> String {
        let f = NumberFormatter(); f.numberStyle = .ordinal
        return f.string(from: NSNumber(value: n)) ?? "\(n)"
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

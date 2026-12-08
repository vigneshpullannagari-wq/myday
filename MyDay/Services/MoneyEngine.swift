import Foundation
import SwiftData

@MainActor
enum MoneyEngine {
    static func accounts(_ context: ModelContext) -> [MoneyAccount] {
        ((try? context.fetch(FetchDescriptor<MoneyAccount>())) ?? []).sorted { $0.order < $1.order }
    }

    /// Bank first, then cash. Created on first use.
    @discardableResult
    static func ensureAccounts(_ context: ModelContext) -> [MoneyAccount] {
        let existing = accounts(context)
        if !existing.isEmpty { return existing }
        let bank = MoneyAccount(name: "Bank", type: "bank", startingBalance: 0, order: 0)
        let cash = MoneyAccount(name: "Cash", type: "cash", startingBalance: 0, order: 1)
        context.insert(bank); context.insert(cash)
        try? context.save()
        return [bank, cash]
    }

    static func defaultAccountID(_ accounts: [MoneyAccount]) -> UUID? {
        (accounts.first { $0.type == "bank" } ?? accounts.first)?.id
    }

    /// Effective account of a transaction (old entries without an account belong to the default one).
    static func account(of e: Expense, accounts: [MoneyAccount]) -> UUID? {
        e.accountID ?? defaultAccountID(accounts)
    }

    static func balance(_ a: MoneyAccount, accounts: [MoneyAccount], transactions: [Expense]) -> Double {
        var b = a.startingBalance
        for t in transactions {
            let from = account(of: t, accounts: accounts)
            if t.isTransfer {
                if from == a.id { b -= t.amount }
                if t.toAccountID == a.id { b += t.amount }
            } else if from == a.id {
                b += t.isIncome ? t.amount : -t.amount
            }
        }
        return b
    }

    static func total(accounts: [MoneyAccount], transactions: [Expense]) -> Double {
        accounts.reduce(0) { $0 + balance($1, accounts: accounts, transactions: transactions) }
    }

    /// Sets the account so its current balance equals `value` (adjusts the starting balance).
    static func setBalance(_ a: MoneyAccount, to value: Double, accounts: [MoneyAccount], transactions: [Expense]) {
        let current = balance(a, accounts: accounts, transactions: transactions)
        a.startingBalance += value - current
    }

    static func spent(in month: Date, _ transactions: [Expense], category: String? = nil) -> Double {
        let start = month.startOfMonth, end = start.adding(months: 1)
        return transactions.filter { $0.isSpend && $0.date >= start && $0.date < end && (category == nil || $0.category == category) }
            .reduce(0) { $0 + $1.amount }
    }

    static func received(in month: Date, _ transactions: [Expense]) -> Double {
        let start = month.startOfMonth, end = start.adding(months: 1)
        return transactions.filter { $0.isIncome && $0.date >= start && $0.date < end }.reduce(0) { $0 + $1.amount }
    }

    /// Posts recurring items whose day has come this month (once per month).
    static func applyRecurring(_ context: ModelContext) {
        let items = (try? context.fetch(FetchDescriptor<RecurringItem>())) ?? []
        guard !items.isEmpty else { return }
        let now = Date()
        let cal = Calendar.current
        let today = cal.component(.day, from: now)
        for r in items {
            if let last = r.lastApplied, cal.isDate(last, equalTo: now, toGranularity: .month) { continue }
            let daysInMonth = cal.range(of: .day, in: .month, for: now)?.count ?? 28
            let due = min(r.dayOfMonth, daysInMonth)
            guard today >= due else { continue }
            let date = cal.date(bySetting: .day, value: due, of: now.startOfMonth) ?? now
            context.insert(Expense(amount: r.amount, category: r.isIncome ? "Income" : r.category, method: "Auto", note: r.title, date: date, isIncome: r.isIncome, accountID: r.accountID))
            r.lastApplied = now
        }
        try? context.save()
    }
}

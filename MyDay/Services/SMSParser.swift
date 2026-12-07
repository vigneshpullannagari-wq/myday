import Foundation

/// Turns an Indian bank / UPI SMS into an expense draft.
struct ParsedTransaction {
    var amount: Double
    var isIncome: Bool
    var merchant: String
    var method: String
    var category: String
    var date: Date
}

enum SMSParser {
    static func parse(_ raw: String) -> ParsedTransaction? {
        let text = raw.replacingOccurrences(of: "\n", with: " ")
        let lower = text.lowercased()

        // Amount: Rs 1,234.50 / Rs.250 / INR 99 / ₹ 40
        guard let amountStr = firstMatch(#"(?:rs\.?|inr|₹)\s*([0-9][0-9,]*(?:\.[0-9]{1,2})?)"#, in: lower),
              let amount = Double(amountStr.replacingOccurrences(of: ",", with: "")), amount > 0 else { return nil }

        let creditWords = ["credited", "received", "deposited", "refund"]
        let debitWords = ["debited", "spent", "paid", "sent", "withdrawn", "purchase", "debit"]
        let firstCredit = creditWords.compactMap { lower.range(of: $0)?.lowerBound }.min()
        let firstDebit = debitWords.compactMap { lower.range(of: $0)?.lowerBound }.min()
        var isIncome = false
        if let c = firstCredit, let d = firstDebit { isIncome = c < d }
        else if firstCredit != nil { isIncome = true }

        var merchant = ""
        let patterns = [
            #"(?:to|towards)\s+(?:vpa\s+)?([a-z0-9][a-z0-9 .&@_\-]{1,40}?)(?:\s+on\s|\s+via\s|\s+ref|\s+upi|\s+avl|\s+not you|\.|,|$)"#,
            #"\bat\s+([a-z0-9][a-z0-9 .&_\-]{1,40}?)(?:\s+on\s|\s+via\s|\s+ref|\s+avl|\.|,|$)"#,
            #"(?:from)\s+([a-z0-9][a-z0-9 .&@_\-]{1,40}?)(?:\s+on\s|\s+via\s|\s+ref|\s+upi|\.|,|$)"#,
            #"info:?\s*([a-z0-9][a-z0-9 .&@_\-/]{1,40}?)(?:\s+avl|\.|,|$)"#
        ]
        for p in patterns {
            if let m = firstMatch(p, in: lower) {
                let cleaned = m.trimmingCharacters(in: .whitespaces)
                if !cleaned.isEmpty, !cleaned.hasPrefix("a/c"), !cleaned.hasPrefix("your") {
                    merchant = prettify(cleaned)
                    break
                }
            }
        }

        let method: String
        if lower.contains("upi") || lower.contains("vpa") || lower.contains("@ok") || lower.contains("@ybl") || lower.contains("@paytm") { method = "UPI" }
        else if lower.contains("card") { method = "Card" }
        else if lower.contains("atm") || lower.contains("withdrawn") { method = "Cash" }
        else { method = "UPI" }

        let category = isIncome ? "Income" : guessCategory(merchant + " " + lower)
        let date = parseDate(lower) ?? Date()
        return ParsedTransaction(amount: amount, isIncome: isIncome, merchant: merchant, method: method, category: category, date: date)
    }

    static func guessCategory(_ text: String) -> String {
        let t = text.lowercased()
        let map: [(String, [String])] = [
            ("Food", ["swiggy", "zomato", "domino", "mcdonald", "kfc", "starbucks", "cafe", "restaurant", "pizza", "burger", "eat", "food", "bakery", "chai", "biryani", "blinkit", "zepto", "instamart", "bigbasket", "dmart", "grocer"]),
            ("Transport", ["uber", "ola", "rapido", "metro", "irctc", "railway", "petrol", "fuel", "hpcl", "iocl", "bpcl", "fastag", "parking", "charge", "tata power", "statiq", "jio-bp", "chargezone", "redbus", "indigo", "air india"]),
            ("Shopping", ["amazon", "flipkart", "myntra", "ajio", "nykaa", "meesho", "decathlon", "croma", "reliance digital", "nike", "adidas", "puma", "store", "mart", "mall"]),
            ("Entertainment", ["netflix", "spotify", "hotstar", "prime video", "bookmyshow", "pvr", "inox", "steam", "xbox", "playstation", "youtube", "apple.com", "game"]),
            ("Bills", ["jio", "airtel", "vi ", "vodafone", "recharge", "electricity", "bescom", "tsspdcl", "broadband", "act fibernet", "gas", "bill", "rent"]),
            ("Health", ["pharm", "apollo", "medplus", "1mg", "netmeds", "hospital", "clinic", "gym", "cult", "whoop", "lab"]),
            ("Education", ["school", "college", "course", "udemy", "coursera", "book", "stationery", "exam", "fees", "ib "])
        ]
        for (cat, keys) in map where keys.contains(where: { t.contains($0) }) { return cat }
        return "Other"
    }

    private static func parseDate(_ lower: String) -> Date? {
        // dd-mm-yy, dd/mm/yyyy, dd-MMM-yy
        let fmts = ["dd-MM-yy", "dd/MM/yy", "dd-MM-yyyy", "dd/MM/yyyy", "dd-MMM-yy", "dd-MMM-yyyy", "ddMMMyy", "yyyy-MM-dd"]
        let regexes = [#"\b(\d{2}[-/]\d{2}[-/]\d{2,4})\b"#, #"\b(\d{2}-[a-z]{3}-\d{2,4})\b"#, #"\b(\d{2}[a-z]{3}\d{2})\b"#, #"\b(\d{4}-\d{2}-\d{2})\b"#]
        for r in regexes {
            if let s = firstMatch(r, in: lower) {
                for f in fmts {
                    let df = DateFormatter()
                    df.locale = Locale(identifier: "en_US_POSIX")
                    df.dateFormat = f
                    if let d = df.date(from: s.capitalized) ?? df.date(from: s), abs(d.timeIntervalSinceNow) < 120 * 86400 {
                        // keep current time-of-day if it's today
                        return d.isSameDay(as: Date()) ? Date() : d.addingTimeInterval(12 * 3600)
                    }
                }
            }
        }
        return nil
    }

    private static func prettify(_ s: String) -> String {
        var out = s
        if let at = out.firstIndex(of: "@") { out = String(out[..<at]) }   // vpa handle
        out = out.replacingOccurrences(of: ".", with: " ").replacingOccurrences(of: "_", with: " ")
        return out.split(separator: " ").prefix(4).map { $0.prefix(1).uppercased() + $0.dropFirst() }.joined(separator: " ")
    }

    private static func firstMatch(_ pattern: String, in text: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard let m = re.firstMatch(in: text, range: range), m.numberOfRanges > 1,
              let r = Range(m.range(at: 1), in: text) else { return nil }
        return String(text[r])
    }
}

enum MoneyCategory {
    static let all = ["Food", "Transport", "Shopping", "Entertainment", "Bills", "Health", "Education", "Gifts", "Other"]

    static func icon(_ c: String) -> String {
        switch c {
        case "Food": return "fork.knife"
        case "Transport": return "car.fill"
        case "Shopping": return "bag.fill"
        case "Entertainment": return "gamecontroller.fill"
        case "Bills": return "bolt.fill"
        case "Health": return "heart.fill"
        case "Education": return "book.fill"
        case "Gifts": return "gift.fill"
        case "Income": return "arrow.down.circle.fill"
        default: return "ellipsis.circle.fill"
        }
    }

    static func colorHex(_ c: String) -> String {
        switch c {
        case "Food": return "FF8A3D"
        case "Transport": return "4C8DFF"
        case "Shopping": return "F25C78"
        case "Entertainment": return "8C78FA"
        case "Bills": return "F5C431"
        case "Health": return "34C759"
        case "Education": return "3DD9B4"
        case "Gifts": return "E87BD8"
        case "Income": return "34C759"
        default: return "9AA0A6"
        }
    }
}

import Foundation

struct FoodItem: Identifiable, Hashable {
    var id: String { name }
    let name: String
    let serving: String
    let calories: Double
    let protein: Double
    let carbs: Double
    let fat: Double
    let category: String
}

enum FoodDatabase {
    static let categories = ["Indian meals", "Breads & rice", "Protein", "Dairy", "Snacks", "Fruit", "Drinks", "Fast food"]

    static let items: [FoodItem] = [
        // Indian meals
        FoodItem(name: "Dal (cooked)", serving: "1 bowl, 200 g", calories: 230, protein: 12, carbs: 34, fat: 5, category: "Indian meals"),
        FoodItem(name: "Rajma", serving: "1 bowl, 200 g", calories: 260, protein: 13, carbs: 38, fat: 6, category: "Indian meals"),
        FoodItem(name: "Chole", serving: "1 bowl, 200 g", calories: 290, protein: 13, carbs: 40, fat: 9, category: "Indian meals"),
        FoodItem(name: "Paneer butter masala", serving: "1 bowl, 200 g", calories: 420, protein: 18, carbs: 14, fat: 32, category: "Indian meals"),
        FoodItem(name: "Palak paneer", serving: "1 bowl, 200 g", calories: 330, protein: 17, carbs: 12, fat: 24, category: "Indian meals"),
        FoodItem(name: "Chicken curry", serving: "1 bowl, 200 g", calories: 320, protein: 30, carbs: 8, fat: 18, category: "Indian meals"),
        FoodItem(name: "Butter chicken", serving: "1 bowl, 200 g", calories: 440, protein: 30, carbs: 12, fat: 30, category: "Indian meals"),
        FoodItem(name: "Chicken biryani", serving: "1 plate, 350 g", calories: 650, protein: 32, carbs: 80, fat: 22, category: "Indian meals"),
        FoodItem(name: "Veg biryani", serving: "1 plate, 350 g", calories: 520, protein: 12, carbs: 85, fat: 15, category: "Indian meals"),
        FoodItem(name: "Sambar", serving: "1 bowl, 200 g", calories: 140, protein: 6, carbs: 20, fat: 4, category: "Indian meals"),
        FoodItem(name: "Mixed veg sabzi", serving: "1 bowl, 150 g", calories: 150, protein: 4, carbs: 15, fat: 8, category: "Indian meals"),
        FoodItem(name: "Egg curry", serving: "2 eggs + gravy", calories: 280, protein: 16, carbs: 8, fat: 20, category: "Indian meals"),
        FoodItem(name: "Fish curry", serving: "1 bowl, 200 g", calories: 280, protein: 28, carbs: 6, fat: 16, category: "Indian meals"),
        FoodItem(name: "Khichdi", serving: "1 bowl, 250 g", calories: 300, protein: 11, carbs: 50, fat: 6, category: "Indian meals"),
        FoodItem(name: "Poha", serving: "1 plate, 200 g", calories: 270, protein: 5, carbs: 45, fat: 8, category: "Indian meals"),
        FoodItem(name: "Upma", serving: "1 plate, 200 g", calories: 250, protein: 6, carbs: 38, fat: 8, category: "Indian meals"),
        FoodItem(name: "Idli", serving: "2 pieces", calories: 120, protein: 4, carbs: 24, fat: 0.5, category: "Indian meals"),
        FoodItem(name: "Dosa (plain)", serving: "1 dosa", calories: 170, protein: 4, carbs: 28, fat: 5, category: "Indian meals"),
        FoodItem(name: "Masala dosa", serving: "1 dosa", calories: 330, protein: 6, carbs: 48, fat: 13, category: "Indian meals"),
        FoodItem(name: "Pesarattu", serving: "1 piece", calories: 180, protein: 9, carbs: 25, fat: 5, category: "Indian meals"),
        FoodItem(name: "Paneer bhurji", serving: "1 bowl, 150 g", calories: 330, protein: 22, carbs: 6, fat: 24, category: "Indian meals"),
        FoodItem(name: "Curd rice", serving: "1 bowl, 250 g", calories: 280, protein: 8, carbs: 45, fat: 7, category: "Indian meals"),
        // Breads & rice
        FoodItem(name: "Roti / chapati", serving: "1 roti", calories: 100, protein: 3, carbs: 18, fat: 2, category: "Breads & rice"),
        FoodItem(name: "Paratha (plain)", serving: "1 paratha", calories: 220, protein: 4, carbs: 30, fat: 9, category: "Breads & rice"),
        FoodItem(name: "Aloo paratha", serving: "1 paratha", calories: 290, protein: 6, carbs: 40, fat: 11, category: "Breads & rice"),
        FoodItem(name: "Naan", serving: "1 naan", calories: 260, protein: 8, carbs: 45, fat: 5, category: "Breads & rice"),
        FoodItem(name: "White rice", serving: "1 cup cooked", calories: 205, protein: 4, carbs: 45, fat: 0.5, category: "Breads & rice"),
        FoodItem(name: "Brown rice", serving: "1 cup cooked", calories: 215, protein: 5, carbs: 45, fat: 2, category: "Breads & rice"),
        FoodItem(name: "Jeera rice", serving: "1 cup", calories: 250, protein: 4, carbs: 45, fat: 6, category: "Breads & rice"),
        FoodItem(name: "Bread slice", serving: "1 slice", calories: 75, protein: 3, carbs: 13, fat: 1, category: "Breads & rice"),
        FoodItem(name: "Oats (cooked with milk)", serving: "1 bowl", calories: 300, protein: 13, carbs: 45, fat: 8, category: "Breads & rice"),
        // Protein
        FoodItem(name: "Egg (boiled)", serving: "1 egg", calories: 78, protein: 6, carbs: 0.6, fat: 5, category: "Protein"),
        FoodItem(name: "Egg whites", serving: "3 whites", calories: 51, protein: 11, carbs: 0.7, fat: 0.2, category: "Protein"),
        FoodItem(name: "Omelette (2 eggs)", serving: "1 omelette", calories: 190, protein: 13, carbs: 2, fat: 14, category: "Protein"),
        FoodItem(name: "Chicken breast (grilled)", serving: "150 g", calories: 250, protein: 46, carbs: 0, fat: 5, category: "Protein"),
        FoodItem(name: "Tandoori chicken", serving: "2 pieces, 200 g", calories: 300, protein: 40, carbs: 6, fat: 12, category: "Protein"),
        FoodItem(name: "Fish (grilled)", serving: "150 g", calories: 200, protein: 35, carbs: 0, fat: 6, category: "Protein"),
        FoodItem(name: "Paneer", serving: "100 g", calories: 265, protein: 18, carbs: 3, fat: 20, category: "Protein"),
        FoodItem(name: "Tofu", serving: "100 g", calories: 145, protein: 15, carbs: 3, fat: 8, category: "Protein"),
        FoodItem(name: "Soya chunks", serving: "50 g dry", calories: 170, protein: 26, carbs: 16, fat: 0.5, category: "Protein"),
        FoodItem(name: "Whey protein", serving: "1 scoop, 30 g", calories: 120, protein: 24, carbs: 3, fat: 1.5, category: "Protein"),
        FoodItem(name: "Sprouts salad", serving: "1 bowl", calories: 150, protein: 10, carbs: 22, fat: 2, category: "Protein"),
        FoodItem(name: "Peanut butter", serving: "2 tbsp", calories: 190, protein: 7, carbs: 7, fat: 16, category: "Protein"),
        // Dairy
        FoodItem(name: "Milk (toned)", serving: "1 glass, 250 ml", calories: 150, protein: 8, carbs: 12, fat: 8, category: "Dairy"),
        FoodItem(name: "Curd / dahi", serving: "1 bowl, 150 g", calories: 90, protein: 5, carbs: 7, fat: 4, category: "Dairy"),
        FoodItem(name: "Greek yogurt", serving: "150 g", calories: 130, protein: 15, carbs: 6, fat: 5, category: "Dairy"),
        FoodItem(name: "Lassi (sweet)", serving: "1 glass", calories: 220, protein: 7, carbs: 32, fat: 7, category: "Dairy"),
        FoodItem(name: "Buttermilk", serving: "1 glass", calories: 40, protein: 2, carbs: 5, fat: 1, category: "Dairy"),
        FoodItem(name: "Cheese slice", serving: "1 slice", calories: 70, protein: 4, carbs: 1, fat: 5, category: "Dairy"),
        // Snacks
        FoodItem(name: "Samosa", serving: "1 piece", calories: 260, protein: 4, carbs: 30, fat: 14, category: "Snacks"),
        FoodItem(name: "Vada pav", serving: "1 piece", calories: 290, protein: 6, carbs: 40, fat: 12, category: "Snacks"),
        FoodItem(name: "Pani puri", serving: "6 pieces", calories: 220, protein: 4, carbs: 36, fat: 7, category: "Snacks"),
        FoodItem(name: "Maggi", serving: "1 packet", calories: 350, protein: 8, carbs: 50, fat: 13, category: "Snacks"),
        FoodItem(name: "Peanuts (roasted)", serving: "30 g", calories: 170, protein: 7, carbs: 5, fat: 14, category: "Snacks"),
        FoodItem(name: "Almonds", serving: "10 pieces", calories: 70, protein: 2.5, carbs: 2.5, fat: 6, category: "Snacks"),
        FoodItem(name: "Protein bar", serving: "1 bar", calories: 200, protein: 20, carbs: 20, fat: 7, category: "Snacks"),
        FoodItem(name: "Biscuits", serving: "4 biscuits", calories: 140, protein: 2, carbs: 20, fat: 6, category: "Snacks"),
        FoodItem(name: "Chips", serving: "1 small packet", calories: 160, protein: 2, carbs: 15, fat: 10, category: "Snacks"),
        // Fruit
        FoodItem(name: "Banana", serving: "1 medium", calories: 105, protein: 1.3, carbs: 27, fat: 0.4, category: "Fruit"),
        FoodItem(name: "Apple", serving: "1 medium", calories: 95, protein: 0.5, carbs: 25, fat: 0.3, category: "Fruit"),
        FoodItem(name: "Mango", serving: "1 cup", calories: 100, protein: 1.4, carbs: 25, fat: 0.6, category: "Fruit"),
        FoodItem(name: "Papaya", serving: "1 cup", calories: 60, protein: 0.7, carbs: 15, fat: 0.4, category: "Fruit"),
        FoodItem(name: "Watermelon", serving: "2 cups", calories: 90, protein: 1.8, carbs: 23, fat: 0.4, category: "Fruit"),
        // Drinks
        FoodItem(name: "Chai with sugar", serving: "1 cup", calories: 90, protein: 2, carbs: 14, fat: 3, category: "Drinks"),
        FoodItem(name: "Coffee with milk", serving: "1 cup", calories: 80, protein: 3, carbs: 10, fat: 3, category: "Drinks"),
        FoodItem(name: "Cold coffee", serving: "1 glass", calories: 250, protein: 7, carbs: 35, fat: 9, category: "Drinks"),
        FoodItem(name: "Fresh juice", serving: "1 glass", calories: 120, protein: 1, carbs: 28, fat: 0, category: "Drinks"),
        FoodItem(name: "Soft drink", serving: "1 can, 330 ml", calories: 140, protein: 0, carbs: 37, fat: 0, category: "Drinks"),
        FoodItem(name: "Protein shake (with milk)", serving: "1 shake", calories: 270, protein: 32, carbs: 15, fat: 9, category: "Drinks"),
        // Fast food
        FoodItem(name: "Pizza slice", serving: "1 slice", calories: 285, protein: 12, carbs: 36, fat: 10, category: "Fast food"),
        FoodItem(name: "Burger", serving: "1 burger", calories: 450, protein: 20, carbs: 45, fat: 20, category: "Fast food"),
        FoodItem(name: "French fries", serving: "Medium", calories: 340, protein: 4, carbs: 44, fat: 16, category: "Fast food"),
        FoodItem(name: "Chicken wrap", serving: "1 wrap", calories: 480, protein: 26, carbs: 50, fat: 18, category: "Fast food"),
        FoodItem(name: "Momos (veg)", serving: "6 pieces", calories: 260, protein: 8, carbs: 40, fat: 7, category: "Fast food"),
        FoodItem(name: "Chicken momos", serving: "6 pieces", calories: 330, protein: 18, carbs: 38, fat: 11, category: "Fast food"),
        FoodItem(name: "Fried rice", serving: "1 plate", calories: 480, protein: 12, carbs: 70, fat: 16, category: "Fast food"),
        FoodItem(name: "Shawarma", serving: "1 roll", calories: 500, protein: 28, carbs: 45, fat: 22, category: "Fast food")
    ]
}

enum Meal: String, CaseIterable, Identifiable {
    case breakfast, lunch, snacks, dinner
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .breakfast: return "sunrise.fill"
        case .lunch: return "sun.max.fill"
        case .snacks: return "carrot.fill"
        case .dinner: return "moon.stars.fill"
        }
    }
    static var now: Meal {
        let h = Calendar.current.component(.hour, from: Date())
        switch h {
        case 4..<11: return .breakfast
        case 11..<16: return .lunch
        case 16..<19: return .snacks
        default: return .dinner
        }
    }
}

struct DayNutrition {
    var calories = 0.0, protein = 0.0, carbs = 0.0, fat = 0.0

    static func of(_ entries: [FoodEntry], on day: Date) -> DayNutrition {
        var n = DayNutrition()
        for e in entries where e.date.isSameDay(as: day) {
            n.calories += e.totalCalories; n.protein += e.totalProtein; n.carbs += e.totalCarbs; n.fat += e.totalFat
        }
        return n
    }
}

enum NutritionTargets {
    static var calories: Double { UserDefaults.standard.double(forKey: Prefs.kcalTarget) }
    static var protein: Double { UserDefaults.standard.double(forKey: Prefs.proteinTarget) }
    static var carbs: Double { UserDefaults.standard.double(forKey: Prefs.carbsTarget) }
    static var fat: Double { UserDefaults.standard.double(forKey: Prefs.fatTarget) }
    static var water: Double { UserDefaults.standard.double(forKey: Prefs.waterTarget) }
}

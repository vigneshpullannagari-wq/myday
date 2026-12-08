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
        FoodItem(name: "Shawarma", serving: "1 roll", calories: 500, protein: 28, carbs: 45, fat: 22, category: "Fast food"),
        FoodItem(name: "Aloo gobi", serving: "1 bowl, 150 g", calories: 180, protein: 4, carbs: 18, fat: 10, category: "Indian meals"),
        FoodItem(name: "Bhindi masala", serving: "1 bowl, 150 g", calories: 160, protein: 3, carbs: 14, fat: 10, category: "Indian meals"),
        FoodItem(name: "Baingan bharta", serving: "1 bowl, 150 g", calories: 150, protein: 3, carbs: 12, fat: 10, category: "Indian meals"),
        FoodItem(name: "Kadhi", serving: "1 bowl, 200 g", calories: 180, protein: 6, carbs: 16, fat: 10, category: "Indian meals"),
        FoodItem(name: "Pav bhaji", serving: "2 pav + bhaji", calories: 450, protein: 10, carbs: 60, fat: 18, category: "Indian meals"),
        FoodItem(name: "Chole bhature", serving: "1 plate", calories: 650, protein: 16, carbs: 75, fat: 32, category: "Indian meals"),
        FoodItem(name: "Rasam", serving: "1 bowl", calories: 80, protein: 3, carbs: 12, fat: 2, category: "Indian meals"),
        FoodItem(name: "Lemon rice", serving: "1 plate, 250 g", calories: 350, protein: 6, carbs: 60, fat: 10, category: "Indian meals"),
        FoodItem(name: "Pulao", serving: "1 plate, 250 g", calories: 380, protein: 8, carbs: 60, fat: 12, category: "Indian meals"),
        FoodItem(name: "Hyderabadi mutton biryani", serving: "1 plate, 350 g", calories: 720, protein: 34, carbs: 75, fat: 30, category: "Indian meals"),
        FoodItem(name: "Haleem", serving: "1 bowl, 250 g", calories: 420, protein: 28, carbs: 30, fat: 20, category: "Indian meals"),
        FoodItem(name: "Mutton curry", serving: "1 bowl, 200 g", calories: 400, protein: 30, carbs: 8, fat: 28, category: "Indian meals"),
        FoodItem(name: "Keema", serving: "1 bowl, 200 g", calories: 380, protein: 28, carbs: 8, fat: 26, category: "Indian meals"),
        FoodItem(name: "Chicken 65", serving: "150 g", calories: 380, protein: 28, carbs: 15, fat: 24, category: "Indian meals"),
        FoodItem(name: "Chilli chicken", serving: "1 plate, 200 g", calories: 420, protein: 30, carbs: 20, fat: 24, category: "Indian meals"),
        FoodItem(name: "Paneer tikka", serving: "6 pieces, 150 g", calories: 330, protein: 22, carbs: 8, fat: 24, category: "Indian meals"),
        FoodItem(name: "Matar paneer", serving: "1 bowl, 200 g", calories: 320, protein: 15, carbs: 16, fat: 22, category: "Indian meals"),
        FoodItem(name: "Malai kofta", serving: "1 bowl, 200 g", calories: 450, protein: 10, carbs: 25, fat: 34, category: "Indian meals"),
        FoodItem(name: "Dal makhani", serving: "1 bowl, 200 g", calories: 330, protein: 13, carbs: 30, fat: 18, category: "Indian meals"),
        FoodItem(name: "Moong dal chilla", serving: "2 chillas", calories: 250, protein: 14, carbs: 32, fat: 7, category: "Indian meals"),
        FoodItem(name: "Besan chilla", serving: "2 chillas", calories: 260, protein: 12, carbs: 30, fat: 10, category: "Indian meals"),
        FoodItem(name: "Uttapam", serving: "1 uttapam", calories: 250, protein: 6, carbs: 40, fat: 7, category: "Indian meals"),
        FoodItem(name: "Medu vada", serving: "2 vadas", calories: 280, protein: 8, carbs: 28, fat: 15, category: "Indian meals"),
        FoodItem(name: "Pongal", serving: "1 bowl, 250 g", calories: 320, protein: 9, carbs: 45, fat: 12, category: "Indian meals"),
        FoodItem(name: "Bisi bele bath", serving: "1 bowl, 250 g", calories: 350, protein: 10, carbs: 55, fat: 10, category: "Indian meals"),
        FoodItem(name: "Thali (veg, full)", serving: "1 thali", calories: 850, protein: 25, carbs: 120, fat: 30, category: "Indian meals"),
        FoodItem(name: "Puri", serving: "2 puris", calories: 220, protein: 4, carbs: 26, fat: 12, category: "Breads & rice"),
        FoodItem(name: "Kulcha", serving: "1 kulcha", calories: 250, protein: 7, carbs: 42, fat: 6, category: "Breads & rice"),
        FoodItem(name: "Thepla", serving: "2 theplas", calories: 240, protein: 6, carbs: 32, fat: 10, category: "Breads & rice"),
        FoodItem(name: "Brown bread slice", serving: "1 slice", calories: 70, protein: 3.5, carbs: 12, fat: 1, category: "Breads & rice"),
        FoodItem(name: "Quinoa (cooked)", serving: "1 cup", calories: 220, protein: 8, carbs: 39, fat: 3.5, category: "Breads & rice"),
        FoodItem(name: "Sweet potato (boiled)", serving: "1 medium", calories: 115, protein: 2, carbs: 27, fat: 0.2, category: "Breads & rice"),
        FoodItem(name: "Potato (boiled)", serving: "1 medium", calories: 130, protein: 3, carbs: 30, fat: 0.2, category: "Breads & rice"),
        FoodItem(name: "Muesli with milk", serving: "1 bowl", calories: 330, protein: 11, carbs: 55, fat: 8, category: "Breads & rice"),
        FoodItem(name: "Cornflakes with milk", serving: "1 bowl", calories: 250, protein: 8, carbs: 45, fat: 4, category: "Breads & rice"),
        FoodItem(name: "Pasta (cooked)", serving: "1 cup", calories: 220, protein: 8, carbs: 43, fat: 1.3, category: "Breads & rice"),
        FoodItem(name: "Chicken thigh (cooked)", serving: "150 g", calories: 310, protein: 38, carbs: 0, fat: 17, category: "Protein"),
        FoodItem(name: "Chicken tikka", serving: "6 pieces, 150 g", calories: 260, protein: 36, carbs: 5, fat: 10, category: "Protein"),
        FoodItem(name: "Grilled chicken salad", serving: "1 bowl", calories: 320, protein: 35, carbs: 12, fat: 14, category: "Protein"),
        FoodItem(name: "Prawns (cooked)", serving: "150 g", calories: 150, protein: 30, carbs: 1, fat: 2, category: "Protein"),
        FoodItem(name: "Mutton (cooked, lean)", serving: "100 g", calories: 250, protein: 26, carbs: 0, fat: 16, category: "Protein"),
        FoodItem(name: "Rajma (boiled)", serving: "1 cup", calories: 225, protein: 15, carbs: 40, fat: 1, category: "Protein"),
        FoodItem(name: "Chickpeas (boiled)", serving: "1 cup", calories: 270, protein: 15, carbs: 45, fat: 4, category: "Protein"),
        FoodItem(name: "Moong sprouts", serving: "1 cup", calories: 30, protein: 3, carbs: 6, fat: 0.2, category: "Protein"),
        FoodItem(name: "Tuna (canned)", serving: "100 g", calories: 120, protein: 26, carbs: 0, fat: 1, category: "Protein"),
        FoodItem(name: "Egg bhurji (2 eggs)", serving: "1 serving", calories: 210, protein: 13, carbs: 3, fat: 16, category: "Protein"),
        FoodItem(name: "Mass gainer", serving: "1 scoop + milk", calories: 650, protein: 30, carbs: 100, fat: 12, category: "Protein"),
        FoodItem(name: "Casein protein", serving: "1 scoop", calories: 120, protein: 24, carbs: 3, fat: 1, category: "Protein"),
        FoodItem(name: "Milk (full cream)", serving: "1 glass, 250 ml", calories: 180, protein: 8, carbs: 12, fat: 10, category: "Dairy"),
        FoodItem(name: "Skimmed milk", serving: "1 glass, 250 ml", calories: 90, protein: 9, carbs: 12, fat: 0.5, category: "Dairy"),
        FoodItem(name: "Paneer (low fat)", serving: "100 g", calories: 180, protein: 20, carbs: 4, fat: 10, category: "Dairy"),
        FoodItem(name: "Chaas (masala)", serving: "1 glass", calories: 50, protein: 2, carbs: 5, fat: 2, category: "Dairy"),
        FoodItem(name: "Ghee", serving: "1 tsp", calories: 45, protein: 0, carbs: 0, fat: 5, category: "Dairy"),
        FoodItem(name: "Butter", serving: "1 tsp", calories: 36, protein: 0, carbs: 0, fat: 4, category: "Dairy"),
        FoodItem(name: "Ice cream", serving: "1 scoop", calories: 140, protein: 2.5, carbs: 17, fat: 7, category: "Dairy"),
        FoodItem(name: "Milkshake", serving: "1 glass", calories: 320, protein: 9, carbs: 45, fat: 11, category: "Dairy"),
        FoodItem(name: "Dhokla", serving: "4 pieces", calories: 160, protein: 6, carbs: 24, fat: 4, category: "Snacks"),
        FoodItem(name: "Kachori", serving: "1 piece", calories: 190, protein: 4, carbs: 20, fat: 10, category: "Snacks"),
        FoodItem(name: "Pakora", serving: "5 pieces", calories: 250, protein: 5, carbs: 22, fat: 15, category: "Snacks"),
        FoodItem(name: "Bhel puri", serving: "1 plate", calories: 250, protein: 6, carbs: 40, fat: 8, category: "Snacks"),
        FoodItem(name: "Sev puri", serving: "6 pieces", calories: 280, protein: 5, carbs: 35, fat: 13, category: "Snacks"),
        FoodItem(name: "Makhana (roasted)", serving: "30 g", calories: 110, protein: 3, carbs: 20, fat: 0.5, category: "Snacks"),
        FoodItem(name: "Trail mix", serving: "30 g", calories: 150, protein: 4, carbs: 13, fat: 10, category: "Snacks"),
        FoodItem(name: "Dark chocolate", serving: "20 g", calories: 110, protein: 1.5, carbs: 10, fat: 8, category: "Snacks"),
        FoodItem(name: "Granola bar", serving: "1 bar", calories: 150, protein: 3, carbs: 24, fat: 5, category: "Snacks"),
        FoodItem(name: "Popcorn", serving: "1 bowl", calories: 120, protein: 3, carbs: 20, fat: 4, category: "Snacks"),
        FoodItem(name: "Gulab jamun", serving: "2 pieces", calories: 300, protein: 4, carbs: 40, fat: 14, category: "Snacks"),
        FoodItem(name: "Jalebi", serving: "50 g", calories: 200, protein: 1, carbs: 30, fat: 9, category: "Snacks"),
        FoodItem(name: "Ladoo", serving: "1 piece", calories: 180, protein: 3, carbs: 22, fat: 9, category: "Snacks"),
        FoodItem(name: "Rasgulla", serving: "2 pieces", calories: 190, protein: 4, carbs: 40, fat: 2, category: "Snacks"),
        FoodItem(name: "Cashews", serving: "15 pieces", calories: 160, protein: 5, carbs: 9, fat: 13, category: "Snacks"),
        FoodItem(name: "Walnuts", serving: "5 halves", calories: 130, protein: 3, carbs: 3, fat: 13, category: "Snacks"),
        FoodItem(name: "Hummus with veggies", serving: "1 bowl", calories: 200, protein: 6, carbs: 18, fat: 12, category: "Snacks"),
        FoodItem(name: "Peanut chikki", serving: "1 piece", calories: 130, protein: 4, carbs: 14, fat: 7, category: "Snacks"),
        FoodItem(name: "Orange", serving: "1 medium", calories: 62, protein: 1.2, carbs: 15, fat: 0.2, category: "Fruit"),
        FoodItem(name: "Guava", serving: "1 medium", calories: 68, protein: 2.6, carbs: 14, fat: 1, category: "Fruit"),
        FoodItem(name: "Grapes", serving: "1 cup", calories: 104, protein: 1, carbs: 27, fat: 0.2, category: "Fruit"),
        FoodItem(name: "Pomegranate", serving: "1 cup seeds", calories: 145, protein: 3, carbs: 33, fat: 2, category: "Fruit"),
        FoodItem(name: "Pineapple", serving: "1 cup", calories: 82, protein: 1, carbs: 22, fat: 0.2, category: "Fruit"),
        FoodItem(name: "Chikoo", serving: "1 medium", calories: 85, protein: 0.5, carbs: 20, fat: 1, category: "Fruit"),
        FoodItem(name: "Dates", serving: "3 dates", calories: 66, protein: 0.6, carbs: 18, fat: 0, category: "Fruit"),
        FoodItem(name: "Strawberries", serving: "1 cup", calories: 50, protein: 1, carbs: 12, fat: 0.5, category: "Fruit"),
        FoodItem(name: "Kiwi", serving: "1 kiwi", calories: 42, protein: 0.8, carbs: 10, fat: 0.4, category: "Fruit"),
        FoodItem(name: "Mixed fruit bowl", serving: "1 bowl", calories: 120, protein: 2, carbs: 30, fat: 0.5, category: "Fruit"),
        FoodItem(name: "Black coffee", serving: "1 cup", calories: 5, protein: 0.3, carbs: 0, fat: 0, category: "Drinks"),
        FoodItem(name: "Green tea", serving: "1 cup", calories: 2, protein: 0, carbs: 0, fat: 0, category: "Drinks"),
        FoodItem(name: "Coconut water", serving: "1 glass", calories: 45, protein: 1.7, carbs: 9, fat: 0.5, category: "Drinks"),
        FoodItem(name: "Sugarcane juice", serving: "1 glass", calories: 180, protein: 0, carbs: 45, fat: 0, category: "Drinks"),
        FoodItem(name: "Mango shake", serving: "1 glass", calories: 300, protein: 7, carbs: 50, fat: 8, category: "Drinks"),
        FoodItem(name: "Energy drink", serving: "1 can", calories: 110, protein: 0, carbs: 28, fat: 0, category: "Drinks"),
        FoodItem(name: "Badam milk", serving: "1 glass", calories: 250, protein: 8, carbs: 30, fat: 10, category: "Drinks"),
        FoodItem(name: "Electrolyte drink", serving: "1 bottle", calories: 60, protein: 0, carbs: 15, fat: 0, category: "Drinks"),
        FoodItem(name: "Paneer wrap", serving: "1 wrap", calories: 450, protein: 18, carbs: 48, fat: 20, category: "Fast food"),
        FoodItem(name: "Veg sandwich", serving: "1 sandwich", calories: 250, protein: 8, carbs: 35, fat: 8, category: "Fast food"),
        FoodItem(name: "Grilled chicken sandwich", serving: "1 sandwich", calories: 380, protein: 28, carbs: 38, fat: 12, category: "Fast food"),
        FoodItem(name: "Subway 6-inch chicken", serving: "1 sub", calories: 330, protein: 24, carbs: 42, fat: 7, category: "Fast food"),
        FoodItem(name: "Chicken nuggets", serving: "6 pieces", calories: 280, protein: 15, carbs: 16, fat: 17, category: "Fast food"),
        FoodItem(name: "Fried chicken", serving: "2 pieces", calories: 480, protein: 32, carbs: 14, fat: 32, category: "Fast food"),
        FoodItem(name: "Hakka noodles", serving: "1 plate", calories: 450, protein: 10, carbs: 65, fat: 16, category: "Fast food"),
        FoodItem(name: "Manchurian (veg)", serving: "1 plate", calories: 350, protein: 8, carbs: 40, fat: 18, category: "Fast food"),
        FoodItem(name: "Pasta in white sauce", serving: "1 plate", calories: 550, protein: 16, carbs: 65, fat: 24, category: "Fast food"),
        FoodItem(name: "Frankie / kathi roll", serving: "1 roll", calories: 420, protein: 18, carbs: 45, fat: 18, category: "Fast food"),
        FoodItem(name: "Domino's margherita (medium)", serving: "2 slices", calories: 400, protein: 16, carbs: 50, fat: 14, category: "Fast food"),
        FoodItem(name: "McAloo Tikki", serving: "1 burger", calories: 340, protein: 8, carbs: 48, fat: 13, category: "Fast food")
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

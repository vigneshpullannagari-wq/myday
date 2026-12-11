import SwiftUI
import SwiftData
import Charts

struct NutritionView: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \FoodEntry.date, order: .reverse) private var entries: [FoodEntry]
    @Query(sort: \Habit.order) private var habits: [Habit]
    @State private var day = Date()
    @State private var addingMeal: Meal?
    @State private var editing: FoodEntry?
    @State private var showTargets = false
    @State private var waterTap = 0
    @AppStorage(Prefs.kcalTarget) private var kcal = 2500.0
    @AppStorage(Prefs.proteinTarget) private var proteinT = 140.0
    @AppStorage(Prefs.carbsTarget) private var carbsT = 300.0
    @AppStorage(Prefs.fatTarget) private var fatT = 75.0
    @AppStorage(Prefs.waterTarget) private var waterT = 3000.0

    private var water: Habit? { habits.first { $0.autoKey == "water" } }

    var body: some View {
        let n = DayNutrition.of(entries, on: day)
        ScrollView {
            VStack(spacing: 16) {
                dayPicker
                DetailLinkCard { NutritionHistoryView() } content: { caloriesCard(n) }
                waterCard
                ForEach(Meal.allCases) { m in mealCard(m) }
                DetailLinkCard { NutritionHistoryView() } content: { weekCard }
            }
            .padding(.horizontal)
            .padding(.bottom, 30)
        }
        .background(Color(.systemGroupedBackground))
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showTargets = true } label: { Image(systemName: "target") }
            }
        }
        .sheet(item: $addingMeal) { m in FoodPickerSheet(meal: m, day: day) }
        .sheet(item: $editing) { e in FoodEntryEditor(entry: e).presentationDetents([.medium]) }
        .sheet(isPresented: $showTargets) { NutritionTargetsSheet() }
        .sensoryFeedback(.impact(weight: .light), trigger: waterTap)
        .onAppear { if let w = water, w.target != waterT { w.target = waterT; try? context.save() } }
        .onChange(of: waterT) { _, v in water?.target = v; try? context.save() }
    }

    private var dayPicker: some View {
        HStack {
            Button { withAnimation { day = day.adding(days: -1) } } label: { Image(systemName: "chevron.left") }
            Spacer()
            Text(day.isSameDay(as: Date()) ? "Today" : day.formatted(.dateTime.weekday(.wide).day().month())).font(.headline)
            Spacer()
            Button { withAnimation { day = day.adding(days: 1) } } label: { Image(systemName: "chevron.right") }
                .disabled(day.isSameDay(as: Date()))
        }
        .padding(.horizontal, 8)
        .padding(.top, 4)
    }

    private func caloriesCard(_ n: DayNutrition) -> some View {
        let left = kcal - n.calories
        return TintCard(tint: Tint.food) {
            HStack(spacing: 20) {
                ZStack {
                    GradientRing(progress: n.calories / max(kcal, 1), tint: Tint.food, lineWidth: 14)
                    VStack(spacing: 0) {
                        Text("\(Int(abs(left)))").font(.system(size: 30, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text(left >= 0 ? "kcal left" : "kcal over").font(.caption).foregroundStyle(.secondary)
                    }
                }
                .frame(width: 130, height: 130)
                VStack(alignment: .leading, spacing: 10) {
                    stat("Eaten", "\(Int(n.calories))", "flame.fill", Tint.food)
                    stat("Target", "\(Int(kcal))", "target", .secondary)
                }
                Spacer(minLength: 0)
            }
            VStack(spacing: 14) {
                MacroBar(name: "Protein", value: n.protein, target: proteinT, tint: Tint.protein)
                MacroBar(name: "Carbs", value: n.carbs, target: carbsT, tint: Tint.carbs)
                MacroBar(name: "Fat", value: n.fat, target: fatT, tint: Tint.fat)
            }
        }
    }

    private func stat(_ label: String, _ value: String, _ icon: String, _ tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Label(label, systemImage: icon).font(.caption).foregroundStyle(tint == .secondary ? Color.secondary : tint)
            Text(value).font(.system(.title2, design: .rounded).weight(.semibold)).monospacedDigit()
        }
    }

    private var waterCard: some View {
        let ml = water?.value(on: day) ?? 0
        return TintCard(tint: Tint.water) {
            HStack(spacing: 18) {
                WaterGlass(progress: ml / max(waterT, 1)).frame(width: 64, height: 86)
                VStack(alignment: .leading, spacing: 4) {
                    NavigationLink { WaterHistoryView() } label: {
                        HStack(spacing: 4) {
                            Text("Water").font(.subheadline).foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption2.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(String(format: "%.1f", ml / 1000)).font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text("of \(String(format: "%.1f", waterT / 1000)) L").foregroundStyle(.secondary)
                    }
                    HStack(spacing: 8) {
                        waterButton("+250", 250)
                        waterButton("+500", 500)
                        Button { addWater(-250) } label: { Image(systemName: "minus") }
                            .buttonStyle(.bordered).buttonBorderShape(.circle).tint(Tint.water)
                    }
                }
                Spacer(minLength: 0)
            }
        }
    }

    private func waterButton(_ t: String, _ ml: Double) -> some View {
        Button(t) { addWater(ml) }
            .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).tint(Tint.water)
            .font(.subheadline.weight(.semibold))
    }

    private func addWater(_ ml: Double) {
        guard let w = water else { return }
        waterTap += 1
        withAnimation { HabitEngine.add(w, ml, on: day, context: context) }
    }

    private func mealCard(_ m: Meal) -> some View {
        let list = entries.filter { $0.meal == m.rawValue && $0.date.isSameDay(as: day) }
        let total = list.reduce(0) { $0 + $1.totalCalories }
        return TintCard {
            HStack {
                Image(systemName: m.icon).foregroundStyle(Tint.food)
                Text(m.title).font(.headline)
                Spacer()
                if total > 0 { Text("\(Int(total)) kcal").font(.subheadline).foregroundStyle(.secondary).monospacedDigit() }
                Button { addingMeal = m } label: { Image(systemName: "plus.circle.fill").font(.title2) }
                    .tint(Tint.food)
            }
            if list.isEmpty {
                Text("Nothing logged").font(.subheadline).foregroundStyle(.tertiary)
            }
            ForEach(list) { e in
                Button { editing = e } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 1) {
                            Text(e.name).foregroundStyle(.primary)
                            Text("\(e.servings == 1 ? "" : "\(Fmt.weight(e.servings))× · ")P \(Int(e.totalProtein)) · C \(Int(e.totalCarbs)) · F \(Int(e.totalFat))")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(Int(e.totalCalories))").font(.subheadline.weight(.semibold)).monospacedDigit()
                    }
                }
                .contextMenu {
                    Button("Delete", systemImage: "trash", role: .destructive) { context.delete(e); try? context.save() }
                }
            }
        }
    }

    private var weekCard: some View {
        let days = (0..<7).reversed().map { Date().startOfDay.adding(days: -$0) }
        let pts = days.map { (date: $0, kcal: DayNutrition.of(entries, on: $0).calories) }
        return TintCard {
            CardHeader(title: "This Week", icon: "chart.bar.fill", tint: Tint.food)
            Chart {
                ForEach(pts, id: \.date) { p in
                    BarMark(x: .value("Day", p.date, unit: .day), y: .value("kcal", p.kcal))
                        .foregroundStyle(Tint.food.gradient).cornerRadius(5)
                }
                RuleMark(y: .value("Target", kcal)).foregroundStyle(.secondary).lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            }
            .chartXAxis { AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.narrow)) } }
            .frame(height: 140)
        }
    }
}

// MARK: - Food picker

struct FoodPickerSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \SavedFood.name) private var saved: [SavedFood]
    @Query(sort: \FoodEntry.date, order: .reverse) private var recent: [FoodEntry]
    var meal: Meal
    var day: Date
    @State private var mealSel: Meal = .snacks
    @State private var search = ""
    @State private var picked: FoodItem?
    @State private var quickAdd = false
    @State private var scanning = false

    private var allFoods: [FoodItem] {
        saved.map { FoodItem(name: $0.name, serving: $0.serving, calories: $0.calories, protein: $0.protein, carbs: $0.carbs, fat: $0.fat, category: "My foods") } + FoodDatabase.items
    }
    private var recentFoods: [FoodItem] {
        var seen = Set<String>(); var out: [FoodItem] = []
        for e in recent where !seen.contains(e.name) {
            seen.insert(e.name)
            out.append(FoodItem(name: e.name, serving: "1 serving", calories: e.calories, protein: e.protein, carbs: e.carbs, fat: e.fat, category: "Recent"))
            if out.count >= 6 { break }
        }
        return out
    }

    var body: some View {
        NavigationStack {
            List {
                Picker("Meal", selection: $mealSel) {
                    ForEach(Meal.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())

                Section {
                    Button { scanning = true } label: { Label("Scan a Barcode", systemImage: "barcode.viewfinder") }
                    Button { quickAdd = true } label: { Label("Quick Add Calories and Macros", systemImage: "square.and.pencil") }
                }
                if search.isEmpty && !recentFoods.isEmpty {
                    Section("Recent") { ForEach(recentFoods) { row($0) } }
                }
                let cats = ["My foods"] + FoodDatabase.categories
                ForEach(cats, id: \.self) { c in
                    let items = allFoods.filter { $0.category == c && (search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)) }
                    if !items.isEmpty { Section(c) { ForEach(items) { row($0) } } }
                }
            }
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search foods")
            .navigationTitle("Add Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } } }
            .sheet(item: $picked) { f in FoodAmountSheet(food: f, meal: mealSel, day: day).presentationDetents([.medium]) }
            .sheet(isPresented: $quickAdd) { QuickMacroSheet(meal: mealSel, day: day, initialName: search) }
            .fullScreenCover(isPresented: $scanning) { BarcodeFoodSheet(meal: mealSel, day: day) }
            .onAppear { mealSel = meal }
        }
    }

    private func row(_ f: FoodItem) -> some View {
        Button { picked = f } label: {
            HStack {
                VStack(alignment: .leading, spacing: 1) {
                    Text(f.name).foregroundStyle(.primary)
                    Text("\(f.serving) · P \(Fmt.number(f.protein)) C \(Fmt.number(f.carbs)) F \(Fmt.number(f.fat))").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(Int(f.calories))").font(.subheadline.weight(.semibold)).monospacedDigit().foregroundStyle(.secondary)
                Image(systemName: "plus.circle.fill").foregroundStyle(Tint.food)
            }
        }
    }
}

struct FoodAmountSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let food: FoodItem
    let meal: Meal
    let day: Date
    @State private var servings = 1.0

    var body: some View {
        NavigationStack {
            VStack(spacing: 18) {
                Text(food.serving).foregroundStyle(.secondary)
                HStack(spacing: 24) {
                    Button { servings = max(0.5, servings - 0.5) } label: { Image(systemName: "minus") }
                        .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large)
                    VStack(spacing: 0) {
                        Text(Fmt.weight(servings)).font(.system(size: 44, weight: .bold, design: .rounded)).monospacedDigit()
                            .contentTransition(.numericText())
                        Text(servings == 1 ? "serving" : "servings").font(.caption).foregroundStyle(.secondary)
                    }
                    .frame(width: 110)
                    Button { servings += 0.5 } label: { Image(systemName: "plus") }
                        .buttonStyle(.bordered).buttonBorderShape(.circle).controlSize(.large)
                }
                HStack(spacing: 0) {
                    macro("kcal", food.calories * servings, Tint.food)
                    macro("Protein", food.protein * servings, Tint.protein)
                    macro("Carbs", food.carbs * servings, Tint.carbs)
                    macro("Fat", food.fat * servings, Tint.fat)
                }
                Button {
                    context.insert(FoodEntry(name: food.name, meal: meal.rawValue, servings: servings, calories: food.calories, protein: food.protein, carbs: food.carbs, fat: food.fat,
                                             date: day.isSameDay(as: Date()) ? Date() : day.startOfDay.addingTimeInterval(13 * 3600)))
                    try? context.save()
                    dismiss()
                } label: { Text("Add to \(meal.title)").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6) }
                .buttonStyle(.borderedProminent).buttonBorderShape(.capsule).controlSize(.large).tint(Tint.food)
                .padding(.horizontal)
            }
            .padding(.top)
            .navigationTitle(food.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } } }
        }
    }

    private func macro(_ t: String, _ v: Double, _ c: Color) -> some View {
        VStack(spacing: 2) {
            Text("\(Int(v.rounded()))").font(.system(.title3, design: .rounded).weight(.semibold)).foregroundStyle(c).monospacedDigit()
            Text(t).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct QuickMacroSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    let meal: Meal
    let day: Date
    var initialName = ""
    @State private var name = ""
    @State private var kcal = ""
    @State private var p = ""
    @State private var c = ""
    @State private var f = ""
    @State private var save = true

    var body: some View {
        NavigationStack {
            Form {
                TextField("Food name", text: $name)
                Section("Per serving") {
                    row("Calories", $kcal, "kcal")
                    row("Protein", $p, "g")
                    row("Carbs", $c, "g")
                    row("Fat", $f, "g")
                }
                Toggle("Save to My Foods", isOn: $save)
            }
            .navigationTitle("Quick Add")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add") {
                        let n = name.trimmingCharacters(in: .whitespaces).isEmpty ? "Quick add" : name
                        let k = Double(kcal) ?? 0, pr = Double(p) ?? 0, cr = Double(c) ?? 0, fa = Double(f) ?? 0
                        context.insert(FoodEntry(name: n, meal: meal.rawValue, servings: 1, calories: k > 0 ? k : pr * 4 + cr * 4 + fa * 9, protein: pr, carbs: cr, fat: fa,
                                                 date: day.isSameDay(as: Date()) ? Date() : day.startOfDay.addingTimeInterval(13 * 3600)))
                        if save && !name.isEmpty { context.insert(SavedFood(name: n, serving: "1 serving", calories: k > 0 ? k : pr * 4 + cr * 4 + fa * 9, protein: pr, carbs: cr, fat: fa)) }
                        try? context.save()
                        dismiss()
                    }
                    .fontWeight(.semibold)
                    .disabled(Double(kcal) == nil && Double(p) == nil)
                }
            }
            .onAppear { name = initialName }
        }
    }

    private func row(_ t: String, _ b: Binding<String>, _ unit: String) -> some View {
        HStack {
            Text(t)
            Spacer()
            TextField("0", text: b).keyboardType(.decimalPad).multilineTextAlignment(.trailing).frame(width: 80)
            Text(unit).foregroundStyle(.secondary).frame(width: 34, alignment: .leading)
        }
    }
}

struct FoodEntryEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var entry: FoodEntry

    var body: some View {
        NavigationStack {
            Form {
                Stepper(value: $entry.servings, in: 0.5...10, step: 0.5) { LabeledContent("Servings", value: Fmt.weight(entry.servings)) }
                Picker("Meal", selection: $entry.meal) { ForEach(Meal.allCases) { Text($0.title).tag($0.rawValue) } }
                LabeledContent("Calories", value: "\(Int(entry.totalCalories)) kcal")
                LabeledContent("Protein / Carbs / Fat", value: "\(Int(entry.totalProtein)) / \(Int(entry.totalCarbs)) / \(Int(entry.totalFat)) g")
                Button("Delete", role: .destructive) { context.delete(entry); try? context.save(); dismiss() }
            }
            .navigationTitle(entry.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { try? context.save(); dismiss() } } }
        }
    }
}

struct NutritionTargetsSheet: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(Prefs.kcalTarget) private var kcal = 2500.0
    @AppStorage(Prefs.proteinTarget) private var protein = 140.0
    @AppStorage(Prefs.carbsTarget) private var carbs = 300.0
    @AppStorage(Prefs.fatTarget) private var fat = 75.0
    @AppStorage(Prefs.waterTarget) private var water = 3000.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Stepper("Calories: \(Int(kcal)) kcal", value: $kcal, in: 1200...5000, step: 50)
                    Stepper("Protein: \(Int(protein)) g", value: $protein, in: 40...300, step: 5)
                    Stepper("Carbs: \(Int(carbs)) g", value: $carbs, in: 50...600, step: 10)
                    Stepper("Fat: \(Int(fat)) g", value: $fat, in: 20...200, step: 5)
                } footer: { Text("A common gym target is about 2 g of protein per kg of body weight.") }
                Section { Stepper("Water: \(String(format: "%.1f", water / 1000)) L", value: $water, in: 1000...6000, step: 250) }
            }
            .navigationTitle("Daily Targets")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}

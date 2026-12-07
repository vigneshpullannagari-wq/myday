import Foundation

enum ExerciseLibrary {
    static let groups: [(String, [String])] = [
        ("Chest", ["Bench Press", "Incline Bench Press", "Incline Dumbbell Press", "Dumbbell Bench Press", "Chest Fly (Cable)", "Pec Deck", "Push-ups", "Dips"]),
        ("Back", ["Deadlift", "Pull-ups", "Lat Pulldown", "Barbell Row", "Seated Cable Row", "Dumbbell Row", "T-Bar Row", "Face Pull", "Straight-Arm Pulldown"]),
        ("Shoulders", ["Overhead Press", "Dumbbell Shoulder Press", "Lateral Raise", "Cable Lateral Raise", "Rear Delt Fly", "Arnold Press", "Shrugs"]),
        ("Legs", ["Squat", "Leg Press", "Romanian Deadlift", "Leg Extension", "Leg Curl", "Bulgarian Split Squat", "Walking Lunges", "Hip Thrust", "Calf Raise", "Hack Squat"]),
        ("Arms", ["Barbell Curl", "Dumbbell Curl", "Hammer Curl", "Preacher Curl", "Cable Curl", "Tricep Pushdown", "Overhead Tricep Extension", "Skull Crushers", "Close-Grip Bench"]),
        ("Core", ["Plank", "Hanging Leg Raise", "Cable Crunch", "Ab Wheel", "Russian Twist"]),
        ("Cardio", ["Treadmill", "Cycling", "Rowing", "Stair Climber", "Jump Rope"])
    ]

    static var all: [String] { groups.flatMap(\.1) }
}

struct SplitTemplate: Identifiable {
    let id = UUID()
    let name: String
    let summary: String
    /// (day name, weekdays 1=Sun…7=Sat, exercises (name, sets, low, high))
    let days: [(String, [Int], [(String, Int, Int, Int)])]

    static let all: [SplitTemplate] = [
        SplitTemplate(name: "Push / Pull / Legs", summary: "6 days · Mon–Sat", days: [
            ("Push", [2, 5], [("Bench Press", 4, 6, 8), ("Overhead Press", 3, 6, 10), ("Incline Dumbbell Press", 3, 8, 12), ("Lateral Raise", 4, 12, 15), ("Tricep Pushdown", 3, 10, 12), ("Overhead Tricep Extension", 3, 10, 12)]),
            ("Pull", [3, 6], [("Deadlift", 3, 4, 6), ("Pull-ups", 3, 6, 10), ("Barbell Row", 3, 8, 10), ("Face Pull", 3, 12, 15), ("Barbell Curl", 3, 8, 12), ("Hammer Curl", 3, 10, 12)]),
            ("Legs", [4, 7], [("Squat", 4, 6, 8), ("Romanian Deadlift", 3, 8, 10), ("Leg Press", 3, 10, 12), ("Leg Curl", 3, 10, 12), ("Calf Raise", 4, 12, 15), ("Hanging Leg Raise", 3, 10, 15)])
        ]),
        SplitTemplate(name: "Upper / Lower", summary: "4 days · Mon Tue Thu Fri", days: [
            ("Upper A", [2], [("Bench Press", 4, 6, 8), ("Barbell Row", 4, 6, 8), ("Overhead Press", 3, 8, 10), ("Lat Pulldown", 3, 8, 12), ("Barbell Curl", 2, 10, 12), ("Tricep Pushdown", 2, 10, 12)]),
            ("Lower A", [3], [("Squat", 4, 6, 8), ("Romanian Deadlift", 3, 8, 10), ("Leg Extension", 3, 10, 12), ("Leg Curl", 3, 10, 12), ("Calf Raise", 4, 12, 15)]),
            ("Upper B", [5], [("Incline Dumbbell Press", 4, 8, 10), ("Pull-ups", 4, 6, 10), ("Dumbbell Shoulder Press", 3, 8, 12), ("Seated Cable Row", 3, 10, 12), ("Lateral Raise", 3, 12, 15), ("Hammer Curl", 2, 10, 12)]),
            ("Lower B", [6], [("Deadlift", 3, 4, 6), ("Bulgarian Split Squat", 3, 8, 10), ("Leg Press", 3, 10, 12), ("Hip Thrust", 3, 8, 12), ("Hanging Leg Raise", 3, 10, 15)])
        ]),
        SplitTemplate(name: "Bro Split", summary: "5 days · one muscle a day", days: [
            ("Chest", [2], [("Bench Press", 4, 6, 8), ("Incline Dumbbell Press", 3, 8, 10), ("Chest Fly (Cable)", 3, 12, 15), ("Dips", 3, 8, 12)]),
            ("Back", [3], [("Deadlift", 3, 4, 6), ("Lat Pulldown", 3, 8, 12), ("Barbell Row", 3, 8, 10), ("Seated Cable Row", 3, 10, 12)]),
            ("Shoulders", [4], [("Overhead Press", 4, 6, 8), ("Lateral Raise", 4, 12, 15), ("Rear Delt Fly", 3, 12, 15), ("Shrugs", 3, 10, 12)]),
            ("Legs", [5], [("Squat", 4, 6, 8), ("Leg Press", 3, 10, 12), ("Leg Curl", 3, 10, 12), ("Calf Raise", 4, 12, 15)]),
            ("Arms", [6], [("Barbell Curl", 3, 8, 12), ("Skull Crushers", 3, 8, 12), ("Hammer Curl", 3, 10, 12), ("Tricep Pushdown", 3, 10, 12)])
        ]),
        SplitTemplate(name: "Full Body", summary: "3 days · Mon Wed Fri", days: [
            ("Full Body A", [2], [("Squat", 3, 6, 8), ("Bench Press", 3, 6, 8), ("Barbell Row", 3, 8, 10), ("Lateral Raise", 2, 12, 15), ("Barbell Curl", 2, 10, 12)]),
            ("Full Body B", [4], [("Deadlift", 3, 4, 6), ("Overhead Press", 3, 6, 8), ("Pull-ups", 3, 6, 10), ("Leg Curl", 2, 10, 12), ("Tricep Pushdown", 2, 10, 12)]),
            ("Full Body C", [6], [("Leg Press", 3, 10, 12), ("Incline Dumbbell Press", 3, 8, 10), ("Seated Cable Row", 3, 10, 12), ("Calf Raise", 3, 12, 15), ("Hammer Curl", 2, 10, 12)])
        ])
    ]
}

struct ProteinFood: Identifiable {
    var id: String { name }
    let name: String
    let grams: Double
    let icon: String

    static let all: [ProteinFood] = [
        ProteinFood(name: "2 eggs", grams: 12, icon: "oval.portrait"),
        ProteinFood(name: "Whey scoop", grams: 24, icon: "takeoutbag.and.cup.and.straw"),
        ProteinFood(name: "Paneer 100g", grams: 18, icon: "square.grid.2x2"),
        ProteinFood(name: "Chicken 150g", grams: 45, icon: "fork.knife"),
        ProteinFood(name: "Dal bowl", grams: 9, icon: "cup.and.saucer"),
        ProteinFood(name: "Curd bowl", grams: 8, icon: "drop"),
        ProteinFood(name: "Soya 50g", grams: 26, icon: "leaf"),
        ProteinFood(name: "Milk glass", grams: 8, icon: "mug"),
        ProteinFood(name: "Chana cup", grams: 15, icon: "circle.grid.3x3"),
        ProteinFood(name: "Fish 150g", grams: 33, icon: "fish")
    ]
}

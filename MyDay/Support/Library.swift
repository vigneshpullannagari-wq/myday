import Foundation

enum ExerciseLibrary {
    struct Item: Hashable { let name: String; let muscle: String; let equipment: String }

    static let muscles = ["Chest", "Back", "Shoulders", "Biceps", "Triceps", "Legs", "Calves", "Core", "Forearms", "Full Body", "Cardio"]
    static let equipment = ["Barbell", "Dumbbell", "Cable", "Machine", "Bodyweight", "Kettlebell", "Plate", "Cardio", "Other"]

    static let items: [Item] = [
        Item(name: "Bench Press", muscle: "Chest", equipment: "Barbell"),
        Item(name: "Incline Bench Press", muscle: "Chest", equipment: "Barbell"),
        Item(name: "Decline Bench Press", muscle: "Chest", equipment: "Barbell"),
        Item(name: "Dumbbell Bench Press", muscle: "Chest", equipment: "Dumbbell"),
        Item(name: "Incline Dumbbell Press", muscle: "Chest", equipment: "Dumbbell"),
        Item(name: "Decline Dumbbell Press", muscle: "Chest", equipment: "Dumbbell"),
        Item(name: "Dumbbell Fly", muscle: "Chest", equipment: "Dumbbell"),
        Item(name: "Incline Dumbbell Fly", muscle: "Chest", equipment: "Dumbbell"),
        Item(name: "Cable Fly", muscle: "Chest", equipment: "Cable"),
        Item(name: "Low-to-High Cable Fly", muscle: "Chest", equipment: "Cable"),
        Item(name: "High-to-Low Cable Fly", muscle: "Chest", equipment: "Cable"),
        Item(name: "Pec Deck", muscle: "Chest", equipment: "Machine"),
        Item(name: "Chest Press Machine", muscle: "Chest", equipment: "Machine"),
        Item(name: "Incline Chest Press Machine", muscle: "Chest", equipment: "Machine"),
        Item(name: "Smith Machine Bench Press", muscle: "Chest", equipment: "Machine"),
        Item(name: "Push-ups", muscle: "Chest", equipment: "Bodyweight"),
        Item(name: "Weighted Push-ups", muscle: "Chest", equipment: "Bodyweight"),
        Item(name: "Chest Dips", muscle: "Chest", equipment: "Bodyweight"),
        Item(name: "Svend Press", muscle: "Chest", equipment: "Plate"),
        Item(name: "Deadlift", muscle: "Back", equipment: "Barbell"),
        Item(name: "Barbell Row", muscle: "Back", equipment: "Barbell"),
        Item(name: "Pendlay Row", muscle: "Back", equipment: "Barbell"),
        Item(name: "T-Bar Row", muscle: "Back", equipment: "Barbell"),
        Item(name: "Rack Pull", muscle: "Back", equipment: "Barbell"),
        Item(name: "Dumbbell Row", muscle: "Back", equipment: "Dumbbell"),
        Item(name: "Chest-Supported Dumbbell Row", muscle: "Back", equipment: "Dumbbell"),
        Item(name: "Pull-ups", muscle: "Back", equipment: "Bodyweight"),
        Item(name: "Chin-ups", muscle: "Back", equipment: "Bodyweight"),
        Item(name: "Weighted Pull-ups", muscle: "Back", equipment: "Bodyweight"),
        Item(name: "Inverted Row", muscle: "Back", equipment: "Bodyweight"),
        Item(name: "Lat Pulldown", muscle: "Back", equipment: "Cable"),
        Item(name: "Close-Grip Lat Pulldown", muscle: "Back", equipment: "Cable"),
        Item(name: "Single-Arm Lat Pulldown", muscle: "Back", equipment: "Cable"),
        Item(name: "Seated Cable Row", muscle: "Back", equipment: "Cable"),
        Item(name: "Straight-Arm Pulldown", muscle: "Back", equipment: "Cable"),
        Item(name: "Face Pull", muscle: "Back", equipment: "Cable"),
        Item(name: "Machine Row", muscle: "Back", equipment: "Machine"),
        Item(name: "Assisted Pull-up", muscle: "Back", equipment: "Machine"),
        Item(name: "Back Extension", muscle: "Back", equipment: "Bodyweight"),
        Item(name: "Good Morning", muscle: "Back", equipment: "Barbell"),
        Item(name: "Overhead Press", muscle: "Shoulders", equipment: "Barbell"),
        Item(name: "Push Press", muscle: "Shoulders", equipment: "Barbell"),
        Item(name: "Seated Dumbbell Press", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Arnold Press", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Lateral Raise", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Seated Lateral Raise", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Cable Lateral Raise", muscle: "Shoulders", equipment: "Cable"),
        Item(name: "Machine Lateral Raise", muscle: "Shoulders", equipment: "Machine"),
        Item(name: "Front Raise", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Cable Front Raise", muscle: "Shoulders", equipment: "Cable"),
        Item(name: "Rear Delt Fly", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Reverse Pec Deck", muscle: "Shoulders", equipment: "Machine"),
        Item(name: "Cable Rear Delt Fly", muscle: "Shoulders", equipment: "Cable"),
        Item(name: "Shoulder Press Machine", muscle: "Shoulders", equipment: "Machine"),
        Item(name: "Upright Row", muscle: "Shoulders", equipment: "Barbell"),
        Item(name: "Barbell Shrug", muscle: "Shoulders", equipment: "Barbell"),
        Item(name: "Dumbbell Shrug", muscle: "Shoulders", equipment: "Dumbbell"),
        Item(name: "Landmine Press", muscle: "Shoulders", equipment: "Barbell"),
        Item(name: "Barbell Curl", muscle: "Biceps", equipment: "Barbell"),
        Item(name: "EZ-Bar Curl", muscle: "Biceps", equipment: "Barbell"),
        Item(name: "Dumbbell Curl", muscle: "Biceps", equipment: "Dumbbell"),
        Item(name: "Hammer Curl", muscle: "Biceps", equipment: "Dumbbell"),
        Item(name: "Incline Dumbbell Curl", muscle: "Biceps", equipment: "Dumbbell"),
        Item(name: "Concentration Curl", muscle: "Biceps", equipment: "Dumbbell"),
        Item(name: "Preacher Curl", muscle: "Biceps", equipment: "Barbell"),
        Item(name: "Machine Preacher Curl", muscle: "Biceps", equipment: "Machine"),
        Item(name: "Cable Curl", muscle: "Biceps", equipment: "Cable"),
        Item(name: "Bayesian Cable Curl", muscle: "Biceps", equipment: "Cable"),
        Item(name: "Rope Hammer Curl", muscle: "Biceps", equipment: "Cable"),
        Item(name: "Spider Curl", muscle: "Biceps", equipment: "Dumbbell"),
        Item(name: "Reverse Curl", muscle: "Biceps", equipment: "Barbell"),
        Item(name: "Tricep Pushdown", muscle: "Triceps", equipment: "Cable"),
        Item(name: "Rope Pushdown", muscle: "Triceps", equipment: "Cable"),
        Item(name: "Overhead Cable Extension", muscle: "Triceps", equipment: "Cable"),
        Item(name: "Single-Arm Pushdown", muscle: "Triceps", equipment: "Cable"),
        Item(name: "Skull Crushers", muscle: "Triceps", equipment: "Barbell"),
        Item(name: "Close-Grip Bench Press", muscle: "Triceps", equipment: "Barbell"),
        Item(name: "Overhead Dumbbell Extension", muscle: "Triceps", equipment: "Dumbbell"),
        Item(name: "Dumbbell Kickback", muscle: "Triceps", equipment: "Dumbbell"),
        Item(name: "Tricep Dips", muscle: "Triceps", equipment: "Bodyweight"),
        Item(name: "Bench Dips", muscle: "Triceps", equipment: "Bodyweight"),
        Item(name: "Diamond Push-ups", muscle: "Triceps", equipment: "Bodyweight"),
        Item(name: "JM Press", muscle: "Triceps", equipment: "Barbell"),
        Item(name: "Machine Tricep Extension", muscle: "Triceps", equipment: "Machine"),
        Item(name: "Back Squat", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Front Squat", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Pause Squat", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Romanian Deadlift", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Sumo Deadlift", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Hip Thrust", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Barbell Lunge", muscle: "Legs", equipment: "Barbell"),
        Item(name: "Goblet Squat", muscle: "Legs", equipment: "Dumbbell"),
        Item(name: "Dumbbell Romanian Deadlift", muscle: "Legs", equipment: "Dumbbell"),
        Item(name: "Bulgarian Split Squat", muscle: "Legs", equipment: "Dumbbell"),
        Item(name: "Walking Lunges", muscle: "Legs", equipment: "Dumbbell"),
        Item(name: "Step-ups", muscle: "Legs", equipment: "Dumbbell"),
        Item(name: "Leg Press", muscle: "Legs", equipment: "Machine"),
        Item(name: "Hack Squat", muscle: "Legs", equipment: "Machine"),
        Item(name: "Smith Machine Squat", muscle: "Legs", equipment: "Machine"),
        Item(name: "Leg Extension", muscle: "Legs", equipment: "Machine"),
        Item(name: "Lying Leg Curl", muscle: "Legs", equipment: "Machine"),
        Item(name: "Seated Leg Curl", muscle: "Legs", equipment: "Machine"),
        Item(name: "Hip Abduction", muscle: "Legs", equipment: "Machine"),
        Item(name: "Hip Adduction", muscle: "Legs", equipment: "Machine"),
        Item(name: "Glute Kickback", muscle: "Legs", equipment: "Cable"),
        Item(name: "Cable Pull-Through", muscle: "Legs", equipment: "Cable"),
        Item(name: "Nordic Curl", muscle: "Legs", equipment: "Bodyweight"),
        Item(name: "Bodyweight Squat", muscle: "Legs", equipment: "Bodyweight"),
        Item(name: "Jump Squat", muscle: "Legs", equipment: "Bodyweight"),
        Item(name: "Standing Calf Raise", muscle: "Calves", equipment: "Machine"),
        Item(name: "Seated Calf Raise", muscle: "Calves", equipment: "Machine"),
        Item(name: "Leg Press Calf Raise", muscle: "Calves", equipment: "Machine"),
        Item(name: "Single-Leg Calf Raise", muscle: "Calves", equipment: "Bodyweight"),
        Item(name: "Smith Machine Calf Raise", muscle: "Calves", equipment: "Machine"),
        Item(name: "Plank", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Side Plank", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Hanging Leg Raise", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Hanging Knee Raise", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Captain's Chair Leg Raise", muscle: "Core", equipment: "Machine"),
        Item(name: "Cable Crunch", muscle: "Core", equipment: "Cable"),
        Item(name: "Ab Wheel Rollout", muscle: "Core", equipment: "Other"),
        Item(name: "Crunch", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Decline Crunch", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Russian Twist", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Bicycle Crunch", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Dead Bug", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Pallof Press", muscle: "Core", equipment: "Cable"),
        Item(name: "Woodchopper", muscle: "Core", equipment: "Cable"),
        Item(name: "Mountain Climbers", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Dragon Flag", muscle: "Core", equipment: "Bodyweight"),
        Item(name: "Wrist Curl", muscle: "Forearms", equipment: "Barbell"),
        Item(name: "Reverse Wrist Curl", muscle: "Forearms", equipment: "Barbell"),
        Item(name: "Farmer's Carry", muscle: "Forearms", equipment: "Dumbbell"),
        Item(name: "Dead Hang", muscle: "Forearms", equipment: "Bodyweight"),
        Item(name: "Plate Pinch", muscle: "Forearms", equipment: "Plate"),
        Item(name: "Clean", muscle: "Full Body", equipment: "Barbell"),
        Item(name: "Power Clean", muscle: "Full Body", equipment: "Barbell"),
        Item(name: "Clean and Press", muscle: "Full Body", equipment: "Barbell"),
        Item(name: "Snatch", muscle: "Full Body", equipment: "Barbell"),
        Item(name: "Thruster", muscle: "Full Body", equipment: "Barbell"),
        Item(name: "Kettlebell Swing", muscle: "Full Body", equipment: "Kettlebell"),
        Item(name: "Kettlebell Goblet Squat", muscle: "Full Body", equipment: "Kettlebell"),
        Item(name: "Turkish Get-up", muscle: "Full Body", equipment: "Kettlebell"),
        Item(name: "Burpees", muscle: "Full Body", equipment: "Bodyweight"),
        Item(name: "Sled Push", muscle: "Full Body", equipment: "Other"),
        Item(name: "Battle Ropes", muscle: "Full Body", equipment: "Other"),
        Item(name: "Medicine Ball Slam", muscle: "Full Body", equipment: "Other"),
        Item(name: "Treadmill Run", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Incline Walk", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Outdoor Run", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Cycling", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Stationary Bike", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Rowing Machine", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Elliptical", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Stair Climber", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Jump Rope", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Swimming", muscle: "Cardio", equipment: "Cardio"),
        Item(name: "Assault Bike", muscle: "Cardio", equipment: "Cardio"),
    ]

    static var groups: [(String, [String])] { muscles.map { m in (m, items.filter { $0.muscle == m }.map(\.name)) } }
    static var all: [String] { items.map(\.name) }
    static func muscle(for name: String) -> String? { items.first { $0.name == name }?.muscle }

    static func icon(for muscle: String) -> String {
        switch muscle {
        case "Chest": return "figure.strengthtraining.traditional"
        case "Back": return "figure.rower"
        case "Shoulders": return "figure.arms.open"
        case "Biceps", "Triceps", "Forearms": return "dumbbell.fill"
        case "Legs", "Calves": return "figure.step.training"
        case "Core": return "figure.core.training"
        case "Cardio": return "figure.run"
        default: return "figure.mixed.cardio"
        }
    }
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

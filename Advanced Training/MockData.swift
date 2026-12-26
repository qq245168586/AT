import Foundation

struct Exercise: Identifiable, Hashable {
    let title: String
    let equipment: String
    let focus: String
    let symbol: String
    let cues: [String]
    var id: String { title }

    static let squat = Exercise(
        title: AppStrings.Exercise.squat,
        equipment: AppStrings.Exercise.dumbbell,
        focus: AppStrings.Exercise.lowerBody,
        symbol: AppSymbol.dumbbellFill,
        cues: AppStrings.Exercise.squatCues
    )
    static let splitSquat = Exercise(
        title: AppStrings.Exercise.splitSquat,
        equipment: AppStrings.Exercise.dumbbell,
        focus: AppStrings.Exercise.unilateral,
        symbol: AppSymbol.strength,
        cues: AppStrings.Exercise.splitSquatCues
    )
    static let press = Exercise(
        title: AppStrings.Exercise.press,
        equipment: AppStrings.Exercise.barbell,
        focus: AppStrings.Exercise.upperBody,
        symbol: AppSymbol.functionalStrength,
        cues: AppStrings.Exercise.pressCues
    )
    static let landing = Exercise(
        title: AppStrings.Exercise.landing,
        equipment: AppStrings.Exercise.bodyweight,
        focus: AppStrings.Exercise.jumpAndLand,
        symbol: AppSymbol.figureCooldown,
        cues: AppStrings.Exercise.landingCues
    )
    static let ankle = Exercise(
        title: AppStrings.Exercise.ankle,
        equipment: AppStrings.Exercise.bodyweight,
        focus: AppStrings.Exercise.mobility,
        symbol: AppSymbol.figureFlexibility,
        cues: AppStrings.Exercise.ankleCues
    )

    static let clean = Exercise(
        title: AppStrings.Exercise.clean,
        equipment: AppStrings.Exercise.barbell,
        focus: AppStrings.Exercise.power,
        symbol: AppSymbol.strength,
        cues: AppStrings.Exercise.cleanCues
    )

    static let catalog = [squat, clean, splitSquat, press, landing, ankle]
}

enum MockData {
    static let phases = [
        (AppStrings.Example.strength, AppStrings.Example.strengthDuration),
        (AppStrings.Exercise.power, AppStrings.Example.powerDuration),
        (AppStrings.Example.jump, AppStrings.Example.jumpDuration)
    ]
}

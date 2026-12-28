import XCTest
@testable import Xomfit

@MainActor
final class CurveSettingTests: XCTestCase {

    private var sut: WorkoutLoggerViewModel!

    override func setUp() {
        super.setUp()
        sut = WorkoutLoggerViewModel()
        sut.startWorkout(name: "Test", userId: "test-user")
        sut.addExercise(ExerciseDatabase.all[0])
        sut.addSet(to: 0)
    }

    override func tearDown() {
        sut.discardWorkout()
        sut = nil
        super.tearDown()
    }

    func testSettingSurvivesSessionRoundTrip() throws {
        sut.setCurveSetting(exerciseIndex: 0, setIndex: 0, to: 3)

        let data = try JSONEncoder().encode(sut.exercises)
        let restored = try JSONDecoder().decode([WorkoutExercise].self, from: data)

        XCTAssertEqual(restored[0].sets[0].curveSetting, 3)
    }

    func testClearingSettingLeavesNil() {
        sut.setCurveSetting(exerciseIndex: 0, setIndex: 0, to: 2)
        sut.setCurveSetting(exerciseIndex: 0, setIndex: 0, to: nil)
        XCTAssertNil(sut.exercises[0].sets[0].curveSetting)
    }

    func testSetsCachedBeforeTheFieldDecodeWithoutASetting() throws {
        let legacy = """
        {"id": "s1", "exerciseId": "e1", "weight": 135, "reps": 8,
         "isPersonalRecord": false, "completedAt": 0}
        """.data(using: .utf8)!
        XCTAssertNil(try JSONDecoder().decode(WorkoutSet.self, from: legacy).curveSetting)
    }

    func testPlateLoadedComboSettingsSplitPegs() {
        XCTAssertEqual(CurveSetting.placement(2, loading: .plateLoaded), "Plates on peg 2")
        XCTAssertEqual(CurveSetting.placement(5, loading: .plateLoaded), "Split plates across pegs 1 and 3")
        XCTAssertEqual(CurveSetting.placement(5, loading: .selectorized), "Lever on 5")
    }
}

/// Each SmartStrength setting is its own load: recommendations never compare across them.
final class CurveSettingHistoryTests: XCTestCase {

    private let exercise = ExerciseDatabase.all[0]
    private var key: String { ExerciseVariant.key(exerciseId: exercise.id) }

    private func set(_ weight: Double, _ reps: Int, _ setting: Int?) -> WorkoutSet {
        WorkoutSet(id: UUID().uuidString, exerciseId: exercise.id, weight: weight, reps: reps,
                   isPersonalRecord: false, completedAt: Date(), curveSetting: setting)
    }

    private func workout(daysAgo: Double, _ sets: [WorkoutSet]) -> Workout {
        Workout(
            id: UUID().uuidString, userId: "u", name: "W",
            exercises: [WorkoutExercise(id: UUID().uuidString, exercise: exercise, sets: sets, notes: nil,
                                        selectedMachineId: "prime-plate-loaded-chest-press")],
            startTime: Date().addingTimeInterval(-daysAgo * 86_400),
            endTime: nil, notes: nil, location: nil, rating: nil
        )
    }

    private func prefill(_ history: ExerciseHistory, _ setting: Int?) -> Double {
        history.prefill(variantKey: key, machineId: "prime-plate-loaded-chest-press",
                        curveSetting: setting, equipment: .machine, ordinal: 0).weight
    }

    func testEachSettingPrefillsFromItsOwnSets() {
        let history = ExerciseHistory(workouts: [workout(daysAgo: 1, [set(140, 10, 1), set(90, 10, 2), set(110, 10, 3)])])
        XCTAssertEqual(prefill(history, 1), 140)
        XCTAssertEqual(prefill(history, 2), 90)
        XCTAssertEqual(prefill(history, 3), 110)
    }

    func testSettingUsesItsLastSessionEvenWhenANewerSessionSkippedIt() {
        let history = ExerciseHistory(workouts: [
            workout(daysAgo: 1, [set(150, 10, 1)]),
            workout(daysAgo: 4, [set(95, 10, 2)]),
        ])
        XCTAssertEqual(prefill(history, 2), 95)
    }

    func testUnusedSettingFallsBackToTheMachinesOtherSettings() {
        let history = ExerciseHistory(workouts: [workout(daysAgo: 1, [set(140, 10, 1)])])
        XCTAssertEqual(prefill(history, 4), 140)
    }

    func testReferenceColumnNeverShowsAnotherSettingsNumber() {
        let history = ExerciseHistory(workouts: [workout(daysAgo: 1, [set(140, 10, 1)])])
        XCTAssertTrue(history.previousSets(variantKey: key, machineId: "prime-plate-loaded-chest-press", curveSetting: 4).isEmpty)
        XCTAssertEqual(history.previousSets(variantKey: key, machineId: "prime-plate-loaded-chest-press", curveSetting: 1).first?.weight, 140)
    }
}

@MainActor
final class CurveSettingSessionTests: XCTestCase {

    private var sut: WorkoutLoggerViewModel!

    override func setUp() {
        super.setUp()
        sut = WorkoutLoggerViewModel()
        sut.startWorkout(name: "Test", userId: "test-user")
        sut.addExercise(ExerciseDatabase.all[0])
        while sut.exercises[0].sets.count < 3 { sut.addSet(to: 0) }
        for (idx, setting) in [1, 2, 1].enumerated() {
            sut.setCurveSetting(exerciseIndex: 0, setIndex: idx, to: setting)
        }
    }

    override func tearDown() {
        sut.discardWorkout()
        sut = nil
        super.tearDown()
    }

    func testCompletedSetOnlyMovesLaterSetsAtTheSameSetting() {
        sut.updateSet(exerciseIndex: 0, setIndex: 0, weight: 100, reps: 10)
        sut.completeSet(exerciseIndex: 0, setIndex: 0)

        XCTAssertEqual(sut.exercises[0].sets[2].weight, 100)
        XCTAssertEqual(sut.exercises[0].sets[1].weight, 0)
    }

    func testLastHintSkipsSetsAtOtherSettings() {
        sut.updateSet(exerciseIndex: 0, setIndex: 0, weight: 100, reps: 10)
        sut.completeSet(exerciseIndex: 0, setIndex: 0)
        sut.updateSet(exerciseIndex: 0, setIndex: 1, weight: 60, reps: 10)
        sut.completeSet(exerciseIndex: 0, setIndex: 1)

        XCTAssertEqual(sut.lastSetHint(exerciseIndex: 0, setIndex: 2)?.weight, 100)
    }
}

@MainActor
final class CurveProgramTests: XCTestCase {

    private var sut: WorkoutLoggerViewModel!

    override func setUp() {
        super.setUp()
        sut = WorkoutLoggerViewModel()
        sut.startWorkout(name: "Test", userId: "test-user")
        sut.addExercise(ExerciseDatabase.all[0])
        while sut.exercises[0].sets.count > 1 { sut.removeSet(exerciseIndex: 0, setIndex: 1) }
    }

    override func tearDown() {
        sut.discardWorkout()
        sut = nil
        super.tearDown()
    }

    func testFiveSetProgramAddsSetsAndTagsThemInOrder() {
        sut.applyCurveProgram(exerciseIndex: 0, settings: Array(CurveSetting.all))
        XCTAssertEqual(sut.exercises[0].sets.map(\.curveSetting), [1, 2, 3, 4, 5])
    }

    func testProgramLeavesCompletedSetsAlone() {
        sut.setCurveSetting(exerciseIndex: 0, setIndex: 0, to: 5)
        sut.updateSet(exerciseIndex: 0, setIndex: 0, weight: 80, reps: 10)
        sut.completeSet(exerciseIndex: 0, setIndex: 0)

        sut.applyCurveProgram(exerciseIndex: 0, settings: [1, 2, 3])

        XCTAssertEqual(sut.exercises[0].sets.map(\.curveSetting), [5, 1, 2, 3])
    }
}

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

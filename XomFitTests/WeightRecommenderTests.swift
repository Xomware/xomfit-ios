import XCTest
@testable import Xomfit

final class WeightRecommenderTests: XCTestCase {

    private func set(_ weight: Double, _ reps: Int, rpe: Double? = nil) -> WorkoutSet {
        WorkoutSet(
            id: UUID().uuidString, exerciseId: "ex", weight: weight, reps: reps,
            rpe: rpe, isPersonalRecord: false, completedAt: Date()
        )
    }

    private func recommend(
        _ sessions: [[WorkoutSet]],
        equipment: Equipment = .barbell,
        targetReps: Int? = nil
    ) -> [WeightRecommender.Prescription] {
        WeightRecommender.recommend(sessions: sessions, equipment: equipment, targetReps: targetReps)
    }

    func testNoHistoryRecommendsNothing() {
        XCTAssertTrue(recommend([]).isEmpty)
    }

    func testSingleSessionWithoutTargetRepeatsIt() {
        let out = recommend([[set(135, 10), set(155, 8), set(175, 5)]])
        XCTAssertEqual(out.map(\.weight), [135, 155, 175])
        XCTAssertEqual(out.map(\.reps), [10, 8, 5])
    }

    // MARK: Target reps

    func testAllTargetRepsHitAddsOneStep() {
        let out = recommend([[set(100, 8), set(100, 8), set(100, 8)]], equipment: .machine, targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [110, 110, 110])
        XCTAssertEqual(out.map(\.reps), [8, 8, 8])
    }

    func testHighRPEHoldsEvenWhenRepsHit() {
        let out = recommend([[set(100, 8, rpe: 9.5), set(100, 8, rpe: 9.5)]], targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [100, 100])
    }

    func testOneMissedSetHolds() {
        let out = recommend([[set(100, 8), set(100, 7)]], targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [100, 100])
        XCTAssertEqual(out.map(\.reps), [8, 7])
    }

    func testMissingTopSetByTwoTwiceDropsOneStep() {
        let out = recommend([[set(200, 6)], [set(200, 5)]], targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [195])
    }

    func testMissingOnceDoesNotDrop() {
        let out = recommend([[set(200, 6)], [set(195, 8)]], targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [200])
    }

    // MARK: No target: double progression against the first session at this weight

    func testTwoRepsAboveStartAtThisWeightAddsStepAndResetsReps() {
        let out = recommend([
            [set(100, 10), set(100, 9)],
            [set(100, 9), set(100, 8)],
            [set(100, 8), set(100, 7)],
        ], equipment: .cable)
        XCTAssertEqual(out.map(\.weight), [110, 110])
        XCTAssertEqual(out.map(\.reps), [8, 7])
    }

    func testOneRepAboveStartHolds() {
        let out = recommend([[set(100, 9)], [set(100, 8)]])
        XCTAssertEqual(out.map(\.weight), [100])
        XCTAssertEqual(out.map(\.reps), [9])
    }

    func testFirstSessionAtNewWeightHolds() {
        let out = recommend([[set(110, 8)], [set(100, 12)]])
        XCTAssertEqual(out.map(\.weight), [110])
    }

    func testFallingTwoBelowStartTwiceDropsOneStep() {
        let out = recommend([[set(100, 6)], [set(100, 6)], [set(100, 8)]], equipment: .dumbbell)
        XCTAssertEqual(out.map(\.weight), [95])
    }

    // MARK: Pattern and step

    func testPyramidShiftsAsAWhole() {
        let out = recommend([[set(135, 8), set(155, 8), set(175, 8)]], targetReps: 8)
        XCTAssertEqual(out.map(\.weight), [140, 160, 180])
    }

    func testStepIsLearnedFromTheLiftersOwnWeights() {
        let sessions = [[set(150, 10)], [set(135, 10)], [set(120, 10)]]
        XCTAssertEqual(WeightRecommender.step(sessions: sessions, equipment: .machine), 15)
    }

    func testStepIsClamped() {
        XCTAssertEqual(WeightRecommender.step(sessions: [[set(101, 5)], [set(100, 5)]], equipment: .barbell), 2.5)
        XCTAssertEqual(WeightRecommender.step(sessions: [[set(200, 5)], [set(100, 5)]], equipment: .barbell), 20)
    }

    func testStepIgnoresJumpsWithinAPyramid() {
        XCTAssertEqual(WeightRecommender.step(sessions: [[set(135, 8), set(155, 8), set(175, 8)]], equipment: .barbell), 5)
    }

    func testStepFallsBackToEquipmentDefault() {
        XCTAssertEqual(WeightRecommender.step(sessions: [[set(100, 5)]], equipment: .machine), 10)
        XCTAssertEqual(WeightRecommender.step(sessions: [[set(100, 5)]], equipment: .barbell), 5)
    }

    func testWeightForDifferentRepsConvertsThroughOneRepMax() {
        XCTAssertEqual(WeightRecommender.weight(forReps: 12, sessions: [[set(200, 5)]], equipment: .barbell), 165)
    }

    func testWeightForSameRepsIsTheRecommendation() {
        XCTAssertEqual(WeightRecommender.weight(forReps: 8, sessions: [[set(100, 8)]], equipment: .barbell), 100)
    }

    func testWeightWithoutHistoryIsNil() {
        XCTAssertNil(WeightRecommender.weight(forReps: 8, sessions: [], equipment: .barbell))
    }

    func testBodyweightSetsAreNotLoaded() {
        let out = recommend([[set(0, 12), set(0, 12)]], equipment: .bodyweight, targetReps: 10)
        XCTAssertEqual(out.map(\.weight), [0, 0])
    }

    func testDropNeverGoesBelowZero() {
        let out = recommend([[set(5, 4)], [set(5, 4)]], equipment: .machine, targetReps: 10)
        XCTAssertEqual(out.map(\.weight), [0])
    }
}

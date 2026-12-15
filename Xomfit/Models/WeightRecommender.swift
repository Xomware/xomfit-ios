import Foundation

/// Next session's numbers for one exercise variant, from the lifter's own
/// history. Last session's set pattern is kept and shifted as a whole, so a
/// pyramid stays a pyramid.
///
/// Progression is judged on the top set (heaviest weight, most reps at it):
/// - Target reps given (template, AI Coach): every set hit them and RPE is not
///   ≥ 9 → +1 step. Top set ≥ 2 short of target in each of the last 2 sessions
///   at this weight → −1 step.
/// - No target: double progression against the first session at this weight.
///   Top set 2+ reps above that start → +1 step, reps reset by the surplus.
///   2+ below it in each of the last 2 sessions → −1 step.
/// Anything else holds.
enum WeightRecommender {

    struct Prescription: Equatable {
        let weight: Double
        let reps: Int
    }

    /// - Parameter sessions: working sets per session, most recent first.
    static func recommend(
        sessions: [[WorkoutSet]],
        equipment: Equipment,
        targetReps: Int? = nil
    ) -> [Prescription] {
        let sessions = sessions.filter { !$0.isEmpty }
        guard let last = sessions.first else { return [] }
        let tops = sessions.map(topSet)
        guard tops[0].weight > 0 else { return last.map { Prescription(weight: $0.weight, reps: $0.reps) } }

        // Sessions in a row, from the most recent, at today's top weight.
        let atWeight = Array(tops.prefix { $0.weight == tops[0].weight })
        let rpes = last.compactMap(\.rpe)
        let grinding = !rpes.isEmpty && rpes.reduce(0, +) / Double(rpes.count) >= 9

        var stepDelta = 0.0
        var repDrop = 0
        if let target = targetReps {
            let missedTwice = atWeight.count >= 2 && atWeight.prefix(2).allSatisfy { $0.reps <= target - 2 }
            if missedTwice {
                stepDelta = -1
            } else if !grinding, last.allSatisfy({ $0.reps >= target }) {
                stepDelta = 1
            }
        } else if let start = atWeight.last?.reps, atWeight.count >= 2 {
            let surplus = tops[0].reps - start
            if atWeight.prefix(2).allSatisfy({ $0.reps <= start - 2 }) && atWeight.count >= 3 {
                stepDelta = -1
            } else if !grinding, surplus >= 2 {
                stepDelta = 1
                repDrop = surplus
            }
        }

        let delta = stepDelta * step(sessions: sessions, equipment: equipment)
        return last.map { set in
            let reps = stepDelta > 0 ? (targetReps ?? max(set.reps - repDrop, 1)) : set.reps
            return Prescription(weight: max(set.weight + delta, 0), reps: reps)
        }
    }

    /// Single working weight for `targetReps`: the recommended top set,
    /// converted through Epley when its reps differ, rounded to the step.
    /// History at 200×5 asked for 12 reps gives 165, not 200.
    static func weight(forReps targetReps: Int, sessions: [[WorkoutSet]], equipment: Equipment) -> Double? {
        let plan = recommend(sessions: sessions, equipment: equipment)
        guard targetReps > 0, let top = plan.max(by: { $0.weight < $1.weight }), top.weight > 0 else { return nil }
        let increment = step(sessions: sessions, equipment: equipment)
        let raw = top.weight * (1 + Double(top.reps) / 30) / (1 + Double(targetReps) / 30)
        return (raw / increment).rounded() * increment
    }

    /// The load jump this lifter actually makes on this variant: the smallest
    /// change in top-set weight between consecutive sessions, clamped to
    /// 2.5–20. A 15 lb selectorized stack learns 15. Gaps inside one session
    /// are a pyramid, not a step, so they don't count.
    static func step(sessions: [[WorkoutSet]], equipment: Equipment) -> Double {
        let tops = sessions.filter { !$0.isEmpty }.map { topSet($0).weight }
        let gaps = zip(tops, tops.dropFirst()).map { abs($0 - $1) }.filter { $0 > 0 }
        guard let smallest = gaps.min() else { return defaultStep(equipment) }
        return min(max(smallest, 2.5), 20)
    }

    private static func defaultStep(_ equipment: Equipment) -> Double {
        switch equipment {
        case .machine, .cable: return 10
        default: return 5
        }
    }

    private static func topSet(_ sets: [WorkoutSet]) -> WorkoutSet {
        sets.max { ($0.weight, $0.reps) < ($1.weight, $1.reps) }!
    }
}

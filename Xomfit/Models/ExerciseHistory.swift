import Foundation

/// The lifter's past workouts, indexed once per session for the active-workout
/// screen. Every set row reads from this on every render, and
/// `WorkoutService.fetchWorkoutsFromCache` decodes the entire cached history
/// on each call — doing that per row per keystroke is what made typing lag.
struct ExerciseHistory {
    private struct Session {
        let sets: [WorkoutSet]
        let machineId: String?
        let date: Date
    }

    /// Enough for the recommender's rules and step inference.
    private static let sessionsKept = 6

    /// Working sets (drop sets excluded) per session, newest first, keyed by
    /// `ExerciseVariant.key`.
    private let sessionsByKey: [String: [Session]]
    /// Heaviest set ever logged per exercise id, tie-broken on reps.
    let personalRecords: [String: WorkoutSet]

    init(workouts: [Workout]) {
        var sessions: [String: [Session]] = [:]
        var records: [String: WorkoutSet] = [:]

        for workout in workouts.sorted(by: { $0.startTime > $1.startTime }) {
            for logged in workout.exercises {
                let key = ExerciseVariant.key(for: logged)
                let working = logged.sets.filter { !$0.isDropSet && ($0.weight > 0 || $0.reps > 0) }
                if !working.isEmpty, sessions[key, default: []].count < Self.sessionsKept {
                    sessions[key, default: []].append(Session(sets: working, machineId: logged.selectedMachineId, date: workout.startTime))
                }

                let id = logged.exercise.id
                for set in logged.sets where set.weight > 0 && set.reps > 0 {
                    guard let best = records[id] else { records[id] = set; continue }
                    if set.weight > best.weight || (set.weight == best.weight && set.reps > best.reps) {
                        records[id] = set
                    }
                }
            }
        }
        sessionsByKey = sessions
        personalRecords = records
    }

    /// Past sessions of a variant, newest first. With a machine, only sessions
    /// on that machine — plate-loaded leverage differs enough between machines
    /// that another machine's weight is a bad guess. Falls back to every
    /// session of the variant when that machine has none yet, which includes
    /// everything logged before the machine was persisted.
    func sessions(variantKey: String, machineId: String? = nil) -> [[WorkoutSet]] {
        let all = sessionsByKey[variantKey] ?? []
        let onMachine = all.filter { $0.machineId == machineId }
        return (machineId != nil && !onMachine.isEmpty ? onMachine : all).map(\.sets)
    }

    /// Sessions of whichever variant of the exercise was done most recently —
    /// how the lifter does it now, for callers that only know the exercise.
    func sessions(exerciseId: String) -> [[WorkoutSet]] {
        let latest = sessionsByKey
            .filter { $0.key.hasPrefix("\(exerciseId)|") }
            .max { ($0.value.first?.date ?? .distantPast) < ($1.value.first?.date ?? .distantPast) }
        return latest?.value.map(\.sets) ?? []
    }

    /// Working sets from the most recent session of a variant, in logged order.
    func previousSets(variantKey: String, machineId: String? = nil) -> [WorkoutSet] {
        sessions(variantKey: variantKey, machineId: machineId).first ?? []
    }

    /// Weight and reps for working set `ordinal` of a variant: the
    /// recommender's prescription for the set in the same position, or its
    /// final set when today has more sets than last time. Zeros when the
    /// variant has never been logged.
    func prefill(
        variantKey: String,
        machineId: String? = nil,
        equipment: Equipment,
        ordinal: Int
    ) -> (weight: Double, reps: Int) {
        let plan = WeightRecommender.recommend(
            sessions: sessions(variantKey: variantKey, machineId: machineId),
            equipment: equipment
        )
        guard let last = plan.last else { return (0, 0) }
        let set = plan.indices.contains(ordinal) ? plan[ordinal] : last
        return (set.weight, set.reps)
    }
}

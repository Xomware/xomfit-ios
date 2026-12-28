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
    ///
    /// With a curve setting, only that setting's sets, falling back to the
    /// machine's other settings when it has never been used.
    func sessions(variantKey: String, machineId: String? = nil, curveSetting: Int? = nil) -> [[WorkoutSet]] {
        let all = sessionsByKey[variantKey] ?? []
        let onMachine = all.filter { $0.machineId == machineId }
        let sessions = (machineId != nil && !onMachine.isEmpty ? onMachine : all).map(\.sets)
        guard let curveSetting else { return sessions }
        let atSetting = Self.filter(sessions, curveSetting: curveSetting)
        return atSetting.isEmpty ? sessions : atSetting
    }

    private static func filter(_ sessions: [[WorkoutSet]], curveSetting: Int) -> [[WorkoutSet]] {
        sessions.map { $0.filter { $0.curveSetting == curveSetting } }.filter { !$0.isEmpty }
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
    /// With a curve setting, the most recent sets at exactly that setting — the
    /// reference column must not show a number from a different load.
    func previousSets(variantKey: String, machineId: String? = nil, curveSetting: Int? = nil) -> [WorkoutSet] {
        let all = sessions(variantKey: variantKey, machineId: machineId)
        guard let curveSetting else { return all.first ?? [] }
        return Self.filter(all, curveSetting: curveSetting).first ?? []
    }

    /// Weight and reps for working set `ordinal` of a variant: the
    /// recommender's prescription for the set in the same position, or its
    /// final set when today has more sets than last time. Zeros when the
    /// variant has never been logged.
    func prefill(
        variantKey: String,
        machineId: String? = nil,
        curveSetting: Int? = nil,
        equipment: Equipment,
        ordinal: Int
    ) -> (weight: Double, reps: Int) {
        let plan = WeightRecommender.recommend(
            sessions: sessions(variantKey: variantKey, machineId: machineId, curveSetting: curveSetting),
            equipment: equipment
        )
        guard let last = plan.last else { return (0, 0) }
        let set = plan.indices.contains(ordinal) ? plan[ordinal] : last
        return (set.weight, set.reps)
    }
}

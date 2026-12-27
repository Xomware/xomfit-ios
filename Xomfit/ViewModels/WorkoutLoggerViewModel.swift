import ActivityKit
import SwiftUI

struct RemainingExercise: Identifiable {
    let index: Int
    let name: String
    /// Sets already resolved, and how many there are in total.
    ///
    /// Carried so the "choose different" rows can say how much of each is left.
    /// A bare list of names says nothing about which one is half-finished.
    var setsDone: Int = 0
    var setsTotal: Int = 0
    var id: Int { index }
}

@MainActor
@Observable
final class WorkoutLoggerViewModel {
    var workoutName: String = ""
    var exercises: [WorkoutExercise] = []
    var startTime = Date()
    var isActive = false
    var isPresented: Bool = false
    var isSaving = false
    var errorMessage: String?
    var location: String = ""
    var rating: Int = 0
    /// Detailed ratings captured at finish time. All categories optional.
    var detailedRatings: WorkoutRatings = .empty

    // MARK: - Soundtrack curation (#387)
    //
    // The finish-workout sheet lets the user add/remove tracks before the workout
    // saves. These overrides are merged with whatever the polling services captured
    // when `finishWorkout` runs.

    /// Manually-added tracks from the finish sheet. Source is "Manual".
    var manualTracks: [WorkoutTrack] = []

    /// Track IDs the user removed (swipe-to-delete) in the finish sheet. Applies to
    /// the merged snapshot of (Apple Music + Spotify + manual).
    var removedTrackIDs: Set<UUID> = []

    /// Captured tracks restored from a force-quit + relaunch. Lives separately
    /// from the per-service in-memory caches (Apple Music / Spotify) because
    /// those reset on `startCapture()` and we don't want to lose the songs
    /// that played BEFORE the quit. Merged into
    /// `curatedTracksSnapshot` so the finish sheet and feed card both see
    /// the full pre-quit + post-quit soundtrack.
    var persistedCapturedTracks: [WorkoutTrack] = []

    /// Featured track id (the soundtrack pick surfaced on the feed card). Set
    /// by tapping the star icon on a soundtrack row in the finish sheet (#410).
    /// At most one track is featured at a time; tapping the same row clears it.
    var featuredTrackId: UUID? = nil

    /// When `false` only the featured track is shared on the feed; the rest of
    /// the captured soundtrack stays private (#410). Default ON to preserve
    /// existing behavior for users who don't touch the toggle.
    var shareFullSoundtrack: Bool = true

    /// Toggle the featured track id. Tapping the same row clears the pick so
    /// the user can fully unstick a featured choice without leaving the sheet.
    func toggleFeaturedTrack(_ id: UUID) {
        if featuredTrackId == id {
            featuredTrackId = nil
        } else {
            featuredTrackId = id
        }
    }

    // Rest timer
    var restTimeRemaining: Double = 0
    var restDuration: Double = 0
    var isRestTimerActive: Bool = false
    /// True when the focus-mode rest timer is collapsed to a banner. Lifted onto
    /// the VM (#409) so the header chip in `ActiveWorkoutView` can tap-to-expand
    /// the fullscreen overlay; `WorkoutFocusView` reads/writes this for its own
    /// minimize chevron + banner background tap. In-memory only.
    var isRestTimerMinimized: Bool = false

    // Pause state — freezes elapsed timer + rest countdown without ending the workout.
    // In-memory only (not persisted).
    var isPaused: Bool = false
    var pausedAt: Date? = nil
    var totalPausedDuration: TimeInterval = 0

    /// Default rest duration in seconds. Reactive stored property; syncs to UserDefaults via didSet.
    var defaultRestDuration: Double = WorkoutLoggerViewModel.loadRestDuration() {
        didSet { UserDefaults.standard.set(defaultRestDuration, forKey: "restDuration") }
    }

    private static func loadRestDuration() -> Double {
        let stored = UserDefaults.standard.double(forKey: "restDuration")
        return stored > 0 ? stored : 90
    }

    // PR celebration — set when a completed set beats the user's record.
    // Kept as data for the finish flow and the notification inbox; what is
    // *shown* is decided by `activeCelebration`.
    var newPR: PersonalRecord? = nil

    /// PRs set during this session, in the order they happened. Feeds the
    /// post-workout summary — `newPR` only ever holds the most recent one.
    private(set) var sessionPRs: [PersonalRecord] = []

    /// Tier promotions earned during this session.
    private(set) var sessionTierUps: [WorkoutSummary.TierUp] = []

    /// Built at finish, held until the summary sheet is dismissed.
    var lastSummary: WorkoutSummary? = nil

    /// The one celebration currently on screen, if any.
    ///
    /// Replaces the old `showPRCelebration` flag. A single slot rather than a
    /// per-kind flag is what lets a tier-up and the PR that caused it resolve to
    /// one banner instead of two — see `present(_:)`.
    private(set) var activeCelebration: Celebration? = nil

    // Exercise transition — shown when all sets of an exercise are complete
    var showExerciseTransition: Bool = false
    var completedExerciseIndex: Int = 0
    var nextExerciseIndex: Int? = nil
    var remainingExercises: [RemainingExercise] = []

    /// Name of the exercise that was just completed (for the transition card header).
    var completedExerciseName: String {
        guard exercises.indices.contains(completedExerciseIndex) else { return "" }
        return exercises[completedExerciseIndex].exercise.name
    }

    /// The next exercise to suggest, if one exists.
    /// Used by the exercise transition card when all sets of an exercise are done.
    var nextExercise: WorkoutExercise? {
        guard let idx = nextExerciseIndex, exercises.indices.contains(idx) else { return nil }
        return exercises[idx]
    }

    /// The upcoming exercise shown during rest timer — computed from the current focus position.
    /// Unlike `nextExercise`, this updates after every set, not just when an exercise completes.
    var upcomingExercise: WorkoutExercise? {
        guard exercises.count > 1 else { return nil }
        // If current exercise still has incomplete sets, no "next" to show
        let currentEx = exercises.indices.contains(focusExerciseIndex) ? exercises[focusExerciseIndex] : nil
        let allCurrentDone = currentEx?.sets.allSatisfy { !$0.isPending } ?? false
        guard allCurrentDone else { return nil }
        // Find next exercise with incomplete sets
        let afterCurrent = exercises.indices.first { idx in
            idx > focusExerciseIndex && exercises[idx].sets.contains { $0.isPending }
        }
        let beforeCurrent = exercises.indices.first { idx in
            idx < focusExerciseIndex && exercises[idx].sets.contains { $0.isPending }
        }
        if let idx = afterCurrent ?? beforeCurrent {
            return exercises[idx]
        }
        return nil
    }

    /// True when every set across all exercises is complete.
    var allExercisesComplete: Bool {
        !exercises.isEmpty && exercises.allSatisfy { ex in
            ex.sets.allSatisfy { !$0.isPending }
        }
    }

    // Focus mode — large gym-floor view
    var focusMode: Bool = false
    var focusExerciseIndex: Int = 0
    var focusSetIndex: Int = 0

    // MARK: - Workout kind (#370)
    /// Format of the in-progress workout. Drives which runner UI is rendered
    /// (`ActiveWorkoutView` vs `TimedCircuitView`).
    var kind: WorkoutKind = .setsReps
    /// Goal duration in whole minutes for `.timedCircuit` / `.amrap` / `.emom`.
    var durationGoalMinutes: Int? = nil
    /// Goal round count for `.amrap` / `.emom`.
    var roundsGoal: Int? = nil

    /// Circuit rotation: which exercise the runner is currently showing.
    /// Wraps modulo `exercises.count`.
    var circuitExerciseIndex: Int = 0
    /// Circuit rotation: how many full rotations through `exercises` the user
    /// has completed. Increments when the index wraps past the last exercise.
    var circuitRound: Int = 0
    /// Round-by-round checkmarks keyed by exercise index. Each entry is the
    /// set of rounds (0-indexed) the user marked complete for that exercise.
    /// Used by `TimedCircuitView` to render per-round check pips.
    var circuitCompletedRounds: [Int: Set<Int>] = [:]

    // Live Activity
    private var liveActivity: Activity<XomfitWidgetAttributes>?
    private var liveActivityUpdateCounter = 0

    // Stored so completeSet can fire PR checks without needing the caller to pass it
    private(set) var activeUserId: String = ""

    /// Stable id for the in-progress workout — used to key local notifications
    /// (#369) so the latest scheduled rest timer replaces any prior pending one
    /// (identifier convention: `"rest-{workoutId}"`).
    private(set) var workoutId: String = UUID().uuidString

    // MARK: - Computed

    var duration: TimeInterval {
        var elapsed = Date().timeIntervalSince(startTime) - totalPausedDuration
        // If currently paused, also subtract the in-progress paused interval so the
        // displayed time stays frozen at the moment of pausing.
        if isPaused, let pausedAt {
            elapsed -= Date().timeIntervalSince(pausedAt)
        }
        return max(0, elapsed)
    }

    var durationString: String {
        let seconds = Int(duration)
        let minutes = seconds / 60
        let hours = minutes / 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes % 60, seconds % 60)
        }
        return String(format: "%d:%02d", minutes, seconds % 60)
    }

    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.sets.count }
    }

    var completedSets: Int {
        exercises.reduce(0) { total, ex in
            total + ex.sets.filter { $0.completedAt != Date.distantPast }.count
        }
    }

    // MARK: - Workout Lifecycle

    /// Starts the once-a-second clock, replacing any previous one.
    private func startSessionTicker() {
        sessionTicker?.invalidate()
        // Added to the main run loop below, so the block always fires on the
        // main thread and can run synchronously instead of hopping via a Task.
        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.tickRestTimer()
                self.tickLiveActivity()
            }
        }
        // `.common` so the countdown keeps moving while a list is being scrolled;
        // the default mode stalls for as long as the finger is down.
        RunLoop.main.add(ticker, forMode: .common)
        sessionTicker = ticker
        keepAlive.start(workoutStartedAt: startTime)
    }

    private func stopSessionTicker() {
        sessionTicker?.invalidate()
        sessionTicker = nil
        keepAlive.end()
    }

    func startWorkout(name: String, userId: String = "") {
        // Ask the Garmin to come to the front. It prompts on the watch rather
        // than launching silently — Garmin's design — but that beats expecting
        // the lifter to find XomFit in their activity list with a bar loaded.
        //
        // No equivalent exists for the Apple Watch: iOS cannot launch a watchOS
        // app, so that one is reached through its complication or the app list.
        GarminSyncService.shared.requestOpenOnWatch()

        defaultRestDuration = WorkoutLoggerViewModel.loadRestDuration()
        workoutName = name.isEmpty ? "Workout" : name
        exercises = []
        startTime = Date()
        isActive = true
        errorMessage = nil
        activeUserId = userId
        workoutId = UUID().uuidString
        cachedHistory = nil
        plannedValues = [:]
        startSessionTicker()
        newPR = nil
        activeCelebration = nil
        sessionPRs = []
        sessionTierUps = []
        showExerciseTransition = false
        completedExerciseIndex = 0
        nextExerciseIndex = nil
        remainingExercises = []
        focusMode = false
        focusExerciseIndex = 0
        focusSetIndex = 0
        isPaused = false
        pausedAt = nil
        totalPausedDuration = 0
        kind = .setsReps
        durationGoalMinutes = nil
        roundsGoal = nil
        circuitExerciseIndex = 0
        circuitRound = 0
        circuitCompletedRounds = [:]
        manualTracks = []
        removedTrackIDs = []
        persistedCapturedTracks = []
        featuredTrackId = nil
        shareFullSoundtrack = true
        detailedRatings = .empty
        skipRestTimer()
        startLiveActivity()

        // Begin Now Playing capture — Apple Music only (see NowPlayingService docs).
        // Silent no-op when the user denied Apple Music access.
        NowPlayingService.shared.startCapture()
        // Spotify capture runs in parallel — also a silent no-op when not signed in (#347).
        SpotifyNowPlayingService.shared.startCapture()

        // Persist the fresh session so a force-quit within the first second
        // (rare but possible) still surfaces the resume alert (#399).
        saveActiveSession(force: true)
    }

    func discardWorkout() {
        endSession()
        isPresented = false
    }

    /// Clears session state but leaves the cover up. Finishing uses this so the
    /// summary sheet, which is presented from the cover, survives until Done (#513).
    func endSession() {
        // End the Live Activity for the in-memory session AND any stale activity
        // started in a previous launch (#399). Use the global activities list so
        // discards from a restored-but-rejected session also clean up.
        endLiveActivity()
        Self.endAllOrphanLiveActivities()

        // Cancel both the in-memory and any persisted rest-timer notifications so
        // a discarded workout can't fire a "Rest done" banner.
        NotificationService.shared.cancelRestTimerNotification(workoutId: workoutId)
        if let savedId = Self.peekSavedWorkoutId(), savedId != workoutId {
            NotificationService.shared.cancelRestTimerNotification(workoutId: savedId)
        }

        // Wipe the persisted session — discard means we don't want to offer a resume.
        Self.clearSavedSession()

        workoutName = ""
        exercises = []
        isActive = false
        isSaving = false
        errorMessage = nil
        newPR = nil
        activeCelebration = nil
        sessionPRs = []
        sessionTierUps = []
        showExerciseTransition = false
        completedExerciseIndex = 0
        nextExerciseIndex = nil
        remainingExercises = []
        focusMode = false
        focusExerciseIndex = 0
        focusSetIndex = 0
        isPaused = false
        pausedAt = nil
        totalPausedDuration = 0
        location = ""
        rating = 0
        detailedRatings = .empty
        manualTracks = []
        removedTrackIDs = []
        persistedCapturedTracks = []
        featuredTrackId = nil
        shareFullSoundtrack = true
        kind = .setsReps
        durationGoalMinutes = nil
        roundsGoal = nil
        circuitExerciseIndex = 0
        circuitRound = 0
        circuitCompletedRounds = [:]
        skipRestTimer()

        // Drop any captured Now Playing tracks — discarding the workout discards the soundtrack.
        _ = NowPlayingService.shared.stopCapture()
        _ = SpotifyNowPlayingService.shared.stopCapture()
    }

    func startFromTemplate(_ template: WorkoutTemplate, userId: String) {
        startWorkout(name: template.name, userId: userId)

        var builtExercises: [WorkoutExercise] = []
        for templateExercise in template.exercises {
            var we = WorkoutExercise(
                id: UUID().uuidString,
                exercise: templateExercise.exercise,
                sets: [],
                notes: templateExercise.notes
            )
            we.selectedLaterality = templateExercise.exercise.defaultLaterality
            // Before prefilling, so the sets come from that machine's history.
            we.selectedMachineId = templateExercise.machineId
            we.sets = prefilledSets(for: we, count: templateExercise.targetSets)
            we.restSeconds = templateExercise.restSeconds
            // Carry the template's superset grouping into the live workout (#344).
            we.supersetGroupId = templateExercise.supersetGroupId
            builtExercises.append(we)
        }
        exercises = builtExercises
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    // MARK: - Timed Circuit (#370)

    /// Start a timed-circuit workout: a rotation through `exercises` for
    /// `durationMinutes` total. No per-set reps/weight tracking — the runner
    /// (`TimedCircuitView`) cycles exercises and marks round-by-round completion.
    ///
    /// Each exercise gets a single placeholder set so the saved workout still
    /// renders in history. Sets are marked complete on finish based on
    /// `circuitCompletedRounds`.
    func startTimedCircuit(
        name: String,
        userId: String,
        exercises: [Exercise],
        durationMinutes: Int
    ) {
        startWorkout(name: name, userId: userId)
        kind = .timedCircuit
        durationGoalMinutes = max(1, durationMinutes)

        // Seed one placeholder set per exercise so the saved Workout has rows.
        var built: [WorkoutExercise] = []
        for ex in exercises {
            let placeholderSet = WorkoutSet(
                id: UUID().uuidString,
                exerciseId: ex.id,
                weight: 0,
                reps: 0,
                rpe: nil,
                isPersonalRecord: false,
                completedAt: Date.distantPast
            )
            var we = WorkoutExercise(
                id: UUID().uuidString,
                exercise: ex,
                sets: [placeholderSet],
                notes: nil
            )
            we.selectedLaterality = ex.defaultLaterality
            built.append(we)
        }
        self.exercises = built
        circuitExerciseIndex = 0
        circuitRound = 0
        circuitCompletedRounds = [:]
        updateLiveActivity()
    }

    /// Total elapsed for the active circuit, clamped at the goal duration.
    var circuitElapsedSeconds: Int {
        Int(duration)
    }

    /// Whole seconds remaining toward `durationGoalMinutes`. Floors at 0.
    var circuitRemainingSeconds: Int {
        guard let mins = durationGoalMinutes else { return 0 }
        let total = mins * 60
        return max(0, total - circuitElapsedSeconds)
    }

    /// Fraction of the circuit completed (0...1). Returns 0 when no goal is set.
    var circuitProgress: Double {
        guard let mins = durationGoalMinutes, mins > 0 else { return 0 }
        let total = Double(mins * 60)
        let elapsed = min(Double(circuitElapsedSeconds), total)
        return total > 0 ? elapsed / total : 0
    }

    /// True when the countdown has reached zero.
    var circuitTimeUp: Bool {
        circuitRemainingSeconds == 0 && durationGoalMinutes != nil
    }

    /// The exercise the circuit runner is currently showing, if any.
    var currentCircuitExercise: WorkoutExercise? {
        guard exercises.indices.contains(circuitExerciseIndex) else { return nil }
        return exercises[circuitExerciseIndex]
    }

    /// Advance to the next exercise in the rotation. Wrapping past the last
    /// exercise increments the round counter.
    func advanceCircuitExercise() {
        guard !exercises.isEmpty else { return }
        let next = circuitExerciseIndex + 1
        if next >= exercises.count {
            circuitExerciseIndex = 0
            circuitRound += 1
        } else {
            circuitExerciseIndex = next
        }
    }

    /// Toggle a round checkmark for the current circuit exercise.
    func toggleCurrentCircuitRoundComplete() {
        guard exercises.indices.contains(circuitExerciseIndex) else { return }
        var marks = circuitCompletedRounds[circuitExerciseIndex] ?? []
        if marks.contains(circuitRound) {
            marks.remove(circuitRound)
        } else {
            marks.insert(circuitRound)
        }
        circuitCompletedRounds[circuitExerciseIndex] = marks
    }

    /// True when the current exercise has its current round marked complete.
    var currentCircuitRoundIsComplete: Bool {
        circuitCompletedRounds[circuitExerciseIndex]?.contains(circuitRound) ?? false
    }

    // MARK: - Exercise Management

    func addExercise(_ exercise: Exercise) {
        var workoutExercise = WorkoutExercise(
            id: UUID().uuidString,
            exercise: exercise,
            sets: [],
            notes: nil
        )
        workoutExercise.selectedLaterality = exercise.defaultLaterality
        workoutExercise.sets = prefilledSets(for: workoutExercise, count: 3)
        exercises.append(workoutExercise)
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    /// New sets carrying the recommended numbers for this exact variant and
    /// machine, set by set. This used to stamp the heaviest set from last time
    /// onto every row, keyed by exercise id alone, so a pyramid came back as
    /// all top sets and a rope pushdown inherited the straight-bar weight.
    private func prefilledSets(for exercise: WorkoutExercise, count: Int) -> [WorkoutSet] {
        (0..<count).map { ordinal in
            let values = prefill(for: exercise, ordinal: ordinal)
            let set = WorkoutSet(
                id: UUID().uuidString,
                exerciseId: exercise.exercise.id,
                weight: values.weight,
                reps: values.reps,
                isPersonalRecord: false,
                completedAt: Date.distantPast
            )
            plannedValues[set.id] = values
            return set
        }
    }

    /// What the app filled into each pending set, by set id. A set still
    /// holding its planned numbers hasn't been touched by the lifter, so it
    /// may follow the weight they actually use. Not persisted: after crash
    /// recovery nothing shifts, which errs toward leaving numbers alone.
    @ObservationIgnored private var plannedValues: [String: (weight: Double, reps: Int)] = [:]

    private func prefill(for exercise: WorkoutExercise, ordinal: Int, curveSetting: Int? = nil) -> (weight: Double, reps: Int) {
        history.prefill(
            variantKey: ExerciseVariant.key(for: exercise),
            machineId: exercise.selectedMachineId,
            curveSetting: curveSetting,
            equipment: exercise.exercise.equipment,
            ordinal: ordinal
        )
    }

    /// Prefill for an existing set. On a curve machine each setting is its own
    /// load, so the set's position counts only earlier sets at its setting.
    private func prefill(for exercise: WorkoutExercise, setIndex: Int) -> (weight: Double, reps: Int) {
        prefill(for: exercise, ordinal: ordinal(in: exercise, setIndex: setIndex),
                curveSetting: exercise.sets[setIndex].curveSetting)
    }

    private func ordinal(in exercise: WorkoutExercise, setIndex: Int) -> Int {
        let setting = exercise.sets[setIndex].curveSetting
        return exercise.sets[..<setIndex].filter { !$0.isDropSet && $0.curveSetting == setting }.count
    }

    /// Applies a change to what an exercise is (variant, machine or the
    /// exercise itself) and re-prefills the pending sets that still hold the
    /// old prefill, so picking "Rope" after adding a pushdown swaps in rope
    /// history. Sets the lifter has typed into or completed are left alone.
    private func changeIdentity(exerciseIndex: Int, _ change: (inout WorkoutExercise) -> Void) {
        guard exercises.indices.contains(exerciseIndex) else { return }
        let before = exercises[exerciseIndex]
        change(&exercises[exerciseIndex])
        let after = exercises[exerciseIndex]
        guard ExerciseVariant.key(for: after) != ExerciseVariant.key(for: before)
            || after.selectedMachineId != before.selectedMachineId else { return }

        if after.selectedMachine?.hasCurveSetting != true {
            for idx in after.sets.indices where after.sets[idx].isPending {
                exercises[exerciseIndex].sets[idx].curveSetting = nil
            }
        }
        for idx in before.sets.indices {
            let set = before.sets[idx]
            guard !set.isDropSet else { continue }
            let old = prefill(for: before, setIndex: idx)
            guard set.isPending, set.weight == old.weight, set.reps == old.reps else { continue }
            let new = prefill(for: exercises[exerciseIndex], setIndex: idx)
            exercises[exerciseIndex].sets[idx].weight = new.weight
            exercises[exerciseIndex].sets[idx].reps = new.reps
            plannedValues[set.id] = new
        }
    }

    func set(exerciseIndex: Int, setIndex: Int) -> WorkoutSet? {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return nil }
        return exercises[exerciseIndex].sets[setIndex]
    }

    /// Returns the "Last" hint value for a specific set row inside the active
    /// session — i.e. the most-recently-completed prior set for this exercise
    /// **in this workout**, falling back to last workout's value when no
    /// in-session set has been completed yet.
    ///
    /// This drives the "Last 90×7" caption beneath the next row, so the user
    /// gets progressive-overload guidance based on what they just hit, instead
    /// of always seeing yesterday's number.
    ///
    /// - Parameters:
    ///   - exerciseIndex: Index into `exercises` of the row being rendered.
    ///   - setIndex: Index of the current set row in that exercise's `sets`
    ///     array; only completed sets with index < `setIndex` are considered
    ///     for the in-session lookup. Drop sets are excluded so dramatic weight
    ///     drops don't anchor the next working-set suggestion.
    func lastSetHint(exerciseIndex: Int, setIndex: Int) -> WorkoutSet? {
        guard exercises.indices.contains(exerciseIndex) else {
            return nil
        }
        let exercise = exercises[exerciseIndex]
        // Walk backwards through prior set indices and grab the first completed
        // non-drop set. Prior sets in `sets` are session sets, so any completed
        // entry here was just logged in this workout.
        if setIndex > 0, exercise.sets.indices.contains(setIndex) {
            for priorIdx in stride(from: setIndex - 1, through: 0, by: -1) {
                guard exercise.sets.indices.contains(priorIdx) else { continue }
                let prior = exercise.sets[priorIdx]
                let isCompleted = prior.completedAt != Date.distantPast
                let sameSetting = prior.curveSetting == exercise.sets[setIndex].curveSetting
                if isCompleted, !prior.isDropSet, sameSetting, prior.weight > 0, prior.reps > 0 {
                    return prior
                }
            }
        }
        // No in-session prior set logged yet — fall back to the set in the same
        // position last session. The heaviest set misled on pyramids: every
        // row pointed at the top set.
        return previousSet(exerciseIndex: exerciseIndex, setIndex: setIndex)
    }

    /// Heaviest set ever performed for an exercise, tie-broken on reps so
    /// `145×6` beats `145×5`. Drives the PR hint + new-PR badge (#250).
    func personalRecordForExercise(_ exerciseId: String) -> WorkoutSet? {
        history.personalRecords[exerciseId]
    }

    // MARK: - Previous performance

    /// Built lazily, once per session. Not observed: it is derived from the
    /// workout cache, and assigning it mid-render must not invalidate the view.
    /// It used to be built once per app launch and never reset, so after
    /// finishing a workout the next session's "previous" column still showed
    /// the session before it.
    @ObservationIgnored private var cachedHistory: ExerciseHistory?

    private var history: ExerciseHistory {
        if let cachedHistory { return cachedHistory }
        // Exclude the in-progress workout, otherwise the "previous" column would
        // mirror what the lifter is typing right now.
        let workouts = activeUserId.isEmpty ? [] : WorkoutService.shared
            .fetchWorkoutsFromCache(userId: activeUserId)
            .filter { $0.id != workoutId }
        let built = ExerciseHistory(workouts: workouts)
        cachedHistory = built
        return built
    }

    /// The working set in the same position last session, for the reference
    /// column every serious tracker shows. Drop sets are skipped on both sides,
    /// so a drop set last time doesn't shift every later set by one.
    func previousSet(exerciseIndex: Int, setIndex: Int) -> WorkoutSet? {
        guard let set = set(exerciseIndex: exerciseIndex, setIndex: setIndex), !set.isDropSet else { return nil }
        let exercise = exercises[exerciseIndex]
        let position = ordinal(in: exercise, setIndex: setIndex)
        let previous = history.previousSets(
            variantKey: ExerciseVariant.key(for: exercise),
            machineId: exercise.selectedMachineId,
            curveSetting: set.curveSetting
        )
        return previous.indices.contains(position) ? previous[position] : nil
    }

    /// What the last removal took out, so the undo toast can put it back.
    struct RemovedExercise {
        let exercise: WorkoutExercise
        let index: Int
        let wasFocused: Bool
        let focusSetIndex: Int
    }

    var lastRemovedExercise: RemovedExercise?

    /// True when any set of the exercise was actually performed. Removing one of
    /// these throws away logged work, so the UI confirms first.
    func hasLoggedSets(at index: Int) -> Bool {
        guard exercises.indices.contains(index) else { return false }
        return exercises[index].sets.contains(where: \.isCompleted)
    }

    func removeExercise(at index: Int) {
        guard exercises.indices.contains(index) else { return }
        let removed = exercises.remove(at: index)
        lastRemovedExercise = RemovedExercise(
            exercise: removed,
            index: index,
            wasFocused: index == focusExerciseIndex,
            focusSetIndex: focusSetIndex
        )

        // The cursor tracks an exercise, not a slot. Removing one above it
        // shifts it up by one; removing the focused one lands on whatever slid
        // into its place, at that exercise's first set still owed.
        if index < focusExerciseIndex {
            focusExerciseIndex -= 1
        } else if index == focusExerciseIndex {
            focusExerciseIndex = min(index, max(exercises.count - 1, 0))
            focusSetIndex = exercises.indices.contains(focusExerciseIndex)
                ? exercises[focusExerciseIndex].sets.firstIndex { $0.isPending } ?? 0
                : 0
        }

        updateLiveActivity()
        saveActiveSession(force: true)
    }

    func undoRemoveExercise() {
        guard let removed = lastRemovedExercise else { return }
        lastRemovedExercise = nil
        // Clamped because other edits may have shortened the list since.
        let index = min(removed.index, exercises.count)
        exercises.insert(removed.exercise, at: index)

        if removed.wasFocused {
            focusExerciseIndex = index
            focusSetIndex = removed.focusSetIndex
        } else if index <= focusExerciseIndex, exercises.count > 1 {
            focusExerciseIndex += 1
        }

        updateLiveActivity()
        saveActiveSession(force: true)
    }

    /// Swaps what an exercise *is*, keeping its position and set count.
    ///
    /// For "I picked the wrong machine". Removing and re-adding would send it
    /// to the end of the workout and throw away the sets already configured for
    /// it — the lifter wants the same slot, doing something else.
    ///
    /// Completed sets are kept: they were performed, and silently deleting
    /// logged work is worse than a workout listing a swapped exercise.
    func replaceExercise(at index: Int, with exercise: Exercise) {
        guard exercises.indices.contains(index) else { return }
        changeIdentity(exerciseIndex: index) { $0.exercise = exercise }
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    /// Moves one exercise a single slot up (-1) or down (+1).
    func moveExercise(from source: Int, direction: Int) {
        let destination = source + direction
        guard exercises.indices.contains(source),
              exercises.indices.contains(destination) else { return }
        // `move(toOffset:)` counts the destination before removal, so moving
        // down has to target one past the neighbour.
        moveExercises(from: IndexSet(integer: source), to: direction > 0 ? destination + 1 : destination)
    }

    func moveExercises(from source: IndexSet, to destination: Int) {
        // Preserve focus on the *same* exercise across the reorder. Without this
        // the integer `focusExerciseIndex` keeps pointing at whatever lift now
        // occupies that slot, silently switching the user's "current exercise".
        let focusedId = exercises.indices.contains(focusExerciseIndex)
            ? exercises[focusExerciseIndex].id
            : nil

        exercises.move(fromOffsets: source, toOffset: destination)

        if let focusedId, let newIndex = exercises.firstIndex(where: { $0.id == focusedId }) {
            focusExerciseIndex = newIndex
        }

        // Match removeExercise: keep the Live Activity in sync and persist the
        // new order so it survives an app quit mid-workout.
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    // MARK: - Exercise Config (Grip / Attachment / Position)

    func setGrip(exerciseIndex: Int, grip: GripType) {
        changeIdentity(exerciseIndex: exerciseIndex) { $0.selectedGrip = $0.selectedGrip == grip ? nil : grip }
    }

    func setAttachment(exerciseIndex: Int, attachment: CableAttachment) {
        changeIdentity(exerciseIndex: exerciseIndex) {
            $0.selectedAttachment = $0.selectedAttachment == attachment ? nil : attachment
        }
    }

    func setPosition(exerciseIndex: Int, position: ExercisePosition) {
        changeIdentity(exerciseIndex: exerciseIndex) {
            $0.selectedPosition = $0.selectedPosition == position ? nil : position
        }
    }

    func setMachine(exerciseIndex: Int, machineId: String) {
        changeIdentity(exerciseIndex: exerciseIndex) {
            $0.selectedMachineId = $0.selectedMachineId == machineId ? nil : machineId
        }
    }

    func setLaterality(exerciseIndex: Int, laterality: Laterality) {
        changeIdentity(exerciseIndex: exerciseIndex) { $0.selectedLaterality = laterality }
    }

    /// Update or clear the per-exercise note. Trims whitespace; treats empty strings as nil.
    func setNotes(exerciseIndex: Int, notes: String?) {
        guard exercises.indices.contains(exerciseIndex) else { return }
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        exercises[exerciseIndex].notes = (trimmed?.isEmpty == false) ? trimmed : nil
    }

    /// Set or clear the per-exercise rest override. Pass nil to fall back to the global default.
    func setRestSeconds(exerciseIndex: Int, seconds: Int?) {
        guard exercises.indices.contains(exerciseIndex) else { return }
        exercises[exerciseIndex].restSeconds = seconds
    }

    // MARK: - Set Management

    func addSet(to exerciseIndex: Int) {
        guard exercises.indices.contains(exerciseIndex) else { return }
        let exercise = exercises[exerciseIndex]

        // Pre-fill weight/reps from the last set if available
        let lastSet = exercise.sets.last
        let newSet = WorkoutSet(
            id: UUID().uuidString,
            exerciseId: exercise.exercise.id,
            weight: lastSet?.weight ?? 0,
            reps: lastSet?.reps ?? 0,
            rpe: nil,
            isPersonalRecord: false,
            completedAt: Date.distantPast   // distantPast = not yet completed
        )
        exercises[exerciseIndex].sets.append(newSet)
        plannedValues[newSet.id] = (newSet.weight, newSet.reps)
    }

    func updateSet(exerciseIndex: Int, setIndex: Int, weight: Double, reps: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        exercises[exerciseIndex].sets[setIndex].weight = weight
        exercises[exerciseIndex].sets[setIndex].reps = reps
    }

    func completeSet(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        // Any pending transition card belongs to the *previous* completion. If
        // the lifter is logging again, that card is stale — clear it before we
        // possibly re-raise it below, so it can never resurface later over a
        // set they've already moved past.
        showExerciseTransition = false

        let isCurrentlyCompleted = exercises[exerciseIndex].sets[setIndex].completedAt != Date.distantPast
        if isCurrentlyCompleted {
            // Toggle off
            exercises[exerciseIndex].sets[setIndex].completedAt = Date.distantPast
            exercises[exerciseIndex].sets[setIndex].isPersonalRecord = false
            exercises[exerciseIndex].sets[setIndex].beatRestTimer = false
        } else {
            exercises[exerciseIndex].sets[setIndex].completedAt = Date()

            // Did they beat the clock? Read *before* `startRestTimer` below
            // replaces the timer with this set's own rest — after that call the
            // answer is always yes and the badge is worthless.
            //
            // `restTimeRemaining > 0` rather than just `isRestTimerActive`: the
            // timer keeps running into overtime, and finishing a set 40 seconds
            // past the buzzer is not beating anything.
            exercises[exerciseIndex].sets[setIndex].beatRestTimer =
                isRestTimerActive && restTimeRemaining > 0 && !isPaused

            // Decide whether to start the rest timer based on superset / drop-set context.
            //
            // Skip rest when:
            //   - The next set on this exercise is a drop set (parent → drop chain stays back-to-back)
            //   - This exercise is mid-superset and another member still has a set queued for this round
            let nextSetIsDropSet: Bool = {
                let nextIdx = setIndex + 1
                let sets = exercises[exerciseIndex].sets
                return sets.indices.contains(nextIdx) && sets[nextIdx].isDropSet
            }()

            let supersetSiblingIndex = nextSupersetMember(after: exerciseIndex, currentSetIndex: setIndex)
            // True when we're mid-superset AND there's another member to rotate
            // to. Still used below to suppress the exercise-transition card.
            let midSupersetRotation = supersetSiblingIndex != nil

            // Start rest after every completed set except when the next set is a
            // drop set (parent → drop chain stays back-to-back). The timer now
            // fires between superset exercises too, so the lifter gets a rest
            // beat while rotating to the sibling movement.
            let shouldStartRest = !nextSetIsDropSet
            if shouldStartRest {
                startRestTimer(for: exerciseIndex)
            }

            // Auto-advance the shared cursor. Supersets jump to the sibling
            // exercise's matching set; everything else steps to the next set
            // still owed.
            //
            // This used to be superset-only, which meant completing a set in
            // list mode left the cursor — and therefore the list highlight and
            // the focus-mode landing spot — pointing at the set just finished.
            if let siblingIdx = supersetSiblingIndex {
                focusExerciseIndex = siblingIdx
                if let nextIncomplete = exercises[siblingIdx].sets.firstIndex(where: { $0.isPending }) {
                    focusSetIndex = nextIncomplete
                } else {
                    focusSetIndex = 0
                }
            } else if focusExerciseIndex == exerciseIndex && focusSetIndex == setIndex {
                focusAdvance()
            }
            let set = exercises[exerciseIndex].sets[setIndex]
            let loggedExercise = exercises[exerciseIndex]

            // Strength rank first — it is local arithmetic, so it resolves
            // before the PR round trip and lets `present(_:)` absorb the PR that
            // caused it rather than showing two banners for one set.
            checkForTierUp(set: set, loggedExercise: loggedExercise)

            // Fire PR check asynchronously — non-blocking
            Task {
                await checkForPR(
                    set: set,
                    loggedExercise: loggedExercise,
                    exerciseIndex: exerciseIndex,
                    setIndex: setIndex
                )
            }

            followCompletedSet(exerciseIndex: exerciseIndex, setIndex: setIndex)

            // Check if all sets in this exercise are now complete
            let allDone = exercises[exerciseIndex].sets.allSatisfy { !$0.isPending }
            if allDone {
                completedExerciseIndex = exerciseIndex

                // Find the next incomplete exercise (prefer one after current, then wrap around)
                let afterCurrent = exercises.indices.first { idx in
                    idx > exerciseIndex && exercises[idx].sets.contains { $0.isPending }
                }
                let beforeCurrent = exercises.indices.first { idx in
                    idx < exerciseIndex && exercises[idx].sets.contains { $0.isPending }
                }
                nextExerciseIndex = afterCurrent ?? beforeCurrent

                // Build remaining exercises list (all incomplete, excluding current)
                remainingExercises = exercises.enumerated().compactMap { idx, ex in
                    guard idx != exerciseIndex,
                          ex.sets.contains(where: { $0.isPending }) else { return nil }
                    return RemainingExercise(
                        index: idx,
                        name: ex.exercise.name,
                        // Resolved, not completed: a skipped set is decided, and
                        // a count that never fills because of one skip is wrong
                        // about the thing it exists to show.
                        setsDone: ex.sets.filter { !$0.isPending }.count,
                        setsTotal: ex.sets.count
                    )
                }

                // Suppress the transition card in these cases:
                //   1. Mid-superset rotation — focus already advanced to the next
                //      member, so no card needed.
                //   2. Timed-circuit workouts — they have their own loop UI
                //      (`TimedCircuitView`), no per-exercise transition (#387).
                //   3. Final exercise of the session — when no other exercise
                //      has incomplete sets left, the user is done and we want
                //      them to head straight to the Finish flow without an
                //      extra modal (#387). The existing "all complete" cue in
                //      the persistent pill / footer is enough.
                // The card used to be suppressed on the final exercise (#387),
                // on the theory that the lifter would head straight to Finish
                // and the footer's "all complete" cue was enough. In practice
                // the session just went quiet with nothing prompting the
                // obvious next action. The card's all-complete state — Add
                // Exercise / Finish Workout — already existed and was simply
                // unreachable.
                if !midSupersetRotation && kind != .timedCircuit {
                    showExerciseTransition = true
                }
            }
        }
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    func removeSet(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        exercises[exerciseIndex].sets.remove(at: setIndex)
    }

    func toggleWeightMode(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        exercises[exerciseIndex].sets[setIndex].weightMode =
            exercises[exerciseIndex].sets[setIndex].weightMode == .total ? .perSide : .total
    }

    func setCurveSetting(exerciseIndex: Int, setIndex: Int, to setting: Int?) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        let set = exercises[exerciseIndex].sets[setIndex]
        let untouched = set.isPending && !set.isDropSet
            && (plannedValues[set.id].map { $0.weight == set.weight && $0.reps == set.reps } ?? (set.weight == 0 && set.reps == 0))
        exercises[exerciseIndex].sets[setIndex].curveSetting = setting
        guard untouched else { return }
        let values = prefill(for: exercises[exerciseIndex], setIndex: setIndex)
        // No history anywhere on this lift: keep the numbers the set already has.
        guard values.weight > 0 || values.reps > 0 else { return }
        exercises[exerciseIndex].sets[setIndex].weight = values.weight
        exercises[exerciseIndex].sets[setIndex].reps = values.reps
        plannedValues[set.id] = values
    }

    /// Tags the exercise's pending working sets with `settings` in order,
    /// adding sets when there are fewer. Completed sets keep what they were done at.
    func applyCurveProgram(exerciseIndex: Int, settings: [Int]) {
        guard exercises.indices.contains(exerciseIndex) else { return }
        var pending = exercises[exerciseIndex].sets.indices.filter {
            exercises[exerciseIndex].sets[$0].isPending && !exercises[exerciseIndex].sets[$0].isDropSet
        }
        while pending.count < settings.count {
            addSet(to: exerciseIndex)
            pending.append(exercises[exerciseIndex].sets.count - 1)
        }
        for (setIndex, setting) in zip(pending, settings) {
            setCurveSetting(exerciseIndex: exerciseIndex, setIndex: setIndex, to: setting)
        }
    }

    // MARK: - Progressive Overload Auto-fill

    /// Moves the lifter's untouched pending sets by however far the completed
    /// set strayed from its plan. Prefilled 100, did 110: the rest go up 10.
    /// A set with nothing planned (no history) takes the completed numbers.
    /// Sets the lifter typed into, completed sets and drop sets are left alone.
    private func followCompletedSet(exerciseIndex: Int, setIndex: Int) {
        let done = exercises[exerciseIndex].sets[setIndex]
        guard !done.isDropSet, done.weight > 0 || done.reps > 0,
              let donePlan = plannedValues[done.id] else { return }
        let delta = done.weight - donePlan.weight

        for idx in exercises[exerciseIndex].sets.indices where idx > setIndex {
            let set = exercises[exerciseIndex].sets[idx]
            guard set.isPending, !set.isDropSet, set.curveSetting == done.curveSetting,
                  let planned = plannedValues[set.id],
                  set.weight == planned.weight, set.reps == planned.reps else { continue }
            let next = (weight: max(planned.weight + delta, 0), reps: planned.reps == 0 ? done.reps : planned.reps)
            exercises[exerciseIndex].sets[idx].weight = next.weight
            exercises[exerciseIndex].sets[idx].reps = next.reps
            plannedValues[set.id] = next
        }
    }

    // MARK: - Supersets

    /// Returns the indices of all exercises sharing this superset group.
    func supersetMembers(groupId: UUID) -> [Int] {
        exercises.indices.filter { exercises[$0].supersetGroupId == groupId }
    }

    /// Returns the indices of all exercises in the same superset as `exerciseIndex`,
    /// or nil if it isn't part of a superset.
    func supersetMembers(forExercise exerciseIndex: Int) -> [Int]? {
        guard exercises.indices.contains(exerciseIndex),
              let groupId = exercises[exerciseIndex].supersetGroupId else { return nil }
        return supersetMembers(groupId: groupId)
    }

    /// Position label inside the group ("A", "B", "C", ...) — used by UI badges.
    /// Wraps to "AA", "BB", ... after Z; the alphabet covers any realistic group size.
    func supersetLetter(forExercise exerciseIndex: Int) -> String? {
        guard let members = supersetMembers(forExercise: exerciseIndex),
              let pos = members.firstIndex(of: exerciseIndex) else { return nil }
        let alphabet = ["A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M",
                        "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z"]
        return alphabet[pos % alphabet.count]
    }

    /// Toggles a superset across the given exercise indices.
    /// - If the indices already share the same group, they are ungrouped.
    /// - Otherwise they all get a new shared group id.
    /// Requires at least 2 valid indices.
    func toggleSuperset(exerciseIndices: [Int]) {
        let validIndices = exerciseIndices.filter { exercises.indices.contains($0) }
        guard validIndices.count >= 2 else { return }

        let groupIds = Set(validIndices.map { exercises[$0].supersetGroupId })
        if groupIds.count == 1, let onlyId = groupIds.first, onlyId != nil {
            // All share the same group — ungroup them
            for idx in validIndices {
                exercises[idx].supersetGroupId = nil
            }
        } else {
            let newGroupId = UUID()
            for idx in validIndices {
                exercises[idx].supersetGroupId = newGroupId
            }
        }
    }

    /// Convenience: group `exerciseIndex` with the next exercise in the list, or
    /// (if it already has a group) ungroup the entire group.
    /// Groups an exercise with any other, not just the one after it.
    ///
    /// "Group with next" is the common case and stays its own entry point, but
    /// a superset is a pairing the lifter chooses — the exercise they want is
    /// often not the one that happens to be next in the list, and reordering
    /// the whole workout to make it adjacent is a poor way to say so.
    ///
    /// Joining an exercise that is already in a group adds to that group rather
    /// than starting a second one, which is what "superset these two" means
    /// when one of them is already paired with something.
    func groupSuperset(exerciseIndex: Int, with otherIndex: Int) {
        guard exerciseIndex != otherIndex,
              exercises.indices.contains(exerciseIndex),
              exercises.indices.contains(otherIndex) else { return }

        if let existing = exercises[otherIndex].supersetGroupId {
            exercises[exerciseIndex].supersetGroupId = existing
            return
        }
        if let existing = exercises[exerciseIndex].supersetGroupId {
            exercises[otherIndex].supersetGroupId = existing
            return
        }
        toggleSuperset(exerciseIndices: [exerciseIndex, otherIndex])
    }

    /// Exercises that can be superset with this one: everything else in the
    /// session that is not already grouped with it.
    func supersetCandidates(for exerciseIndex: Int) -> [Int] {
        guard exercises.indices.contains(exerciseIndex) else { return [] }
        let ownGroup = exercises[exerciseIndex].supersetGroupId
        return exercises.indices.filter { index in
            guard index != exerciseIndex else { return false }
            // Already in the same group, so pairing them again is a no-op.
            if let ownGroup, exercises[index].supersetGroupId == ownGroup { return false }
            return true
        }
    }

    func toggleSupersetWithNext(exerciseIndex: Int) {
        guard exercises.indices.contains(exerciseIndex) else { return }

        if let members = supersetMembers(forExercise: exerciseIndex) {
            for idx in members {
                exercises[idx].supersetGroupId = nil
            }
            return
        }

        let nextIndex = exerciseIndex + 1
        guard exercises.indices.contains(nextIndex) else { return }
        toggleSuperset(exerciseIndices: [exerciseIndex, nextIndex])
    }

    /// During an in-progress superset round, find the next member that still
    /// owes a set at `currentSetIndex`. Returns nil when the current member
    /// finished the round (or it isn't a superset).
    private func nextSupersetMember(after exerciseIndex: Int, currentSetIndex: Int) -> Int? {
        guard let members = supersetMembers(forExercise: exerciseIndex),
              members.count > 1,
              let pos = members.firstIndex(of: exerciseIndex) else { return nil }

        // Iterate ring starting just after the current member
        for offset in 1..<members.count {
            let candidate = members[(pos + offset) % members.count]
            let sets = exercises[candidate].sets
            // Match the same round (same set index) when possible — fall back to any incomplete set.
            if sets.indices.contains(currentSetIndex),
               sets[currentSetIndex].isPending {
                return candidate
            }
            if sets.contains(where: { $0.isPending }) {
                return candidate
            }
        }
        return nil
    }

    // MARK: - Drop Sets

    /// Mark an existing set as a drop set. Optionally reduces weight by 20% if
    /// the set already has a weight value.
    func markSetAsDropSet(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }
        exercises[exerciseIndex].sets[setIndex].isDropSet = true
        let currentWeight = exercises[exerciseIndex].sets[setIndex].weight
        if currentWeight > 0 {
            exercises[exerciseIndex].sets[setIndex].weight = (currentWeight * 0.8).rounded(.toNearestOrEven)
        }
    }

    /// Insert a drop set immediately after `parentSetIndex`. The drop set inherits
    /// reps from the parent and uses 80% of the parent's weight as a reasonable starting point.
    func addDropSet(exerciseIndex: Int, parentSetIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(parentSetIndex) else { return }

        let parent = exercises[exerciseIndex].sets[parentSetIndex]
        let droppedWeight = (parent.weight * 0.8).rounded(.toNearestOrEven)
        let dropSet = WorkoutSet(
            id: UUID().uuidString,
            exerciseId: parent.exerciseId,
            weight: max(droppedWeight, 0),
            reps: parent.reps,
            rpe: nil,
            isPersonalRecord: false,
            completedAt: Date.distantPast,
            weightMode: parent.weightMode,
            isDropSet: true
        )

        // Insert right after the parent. If the parent is itself a drop set, the new
        // drop set still slots immediately after — keeping the chain contiguous.
        let insertIndex = parentSetIndex + 1
        exercises[exerciseIndex].sets.insert(dropSet, at: insertIndex)
    }

    // MARK: - Focus Mode Navigation

    /// The exercise currently in focus, if valid.
    var focusExercise: WorkoutExercise? {
        exercises.indices.contains(focusExerciseIndex) ? exercises[focusExerciseIndex] : nil
    }

    /// The set currently in focus, if valid.
    var focusSet: WorkoutSet? {
        guard let ex = focusExercise,
              ex.sets.indices.contains(focusSetIndex) else { return nil }
        return ex.sets[focusSetIndex]
    }

    /// Advance to the next incomplete set. If the current exercise is done, move to the next exercise.
    func focusAdvance() {
        guard exercises.indices.contains(focusExerciseIndex) else { return }
        let ex = exercises[focusExerciseIndex]

        // Next set still owed in this exercise. Stepping over resolved sets
        // (completed OR skipped) matters now that skipping exists — a raw +1
        // would park the cursor on a set the lifter just dismissed.
        if let nextPending = ex.sets.indices.first(where: { $0 > focusSetIndex && ex.sets[$0].isPending }) {
            focusSetIndex = nextPending
            return
        }

        // Next exercise with work left, landing on its first owed set.
        if let nextEx = exercises.indices.first(where: { $0 > focusExerciseIndex && exercises[$0].sets.contains { $0.isPending } }) {
            focusExerciseIndex = nextEx
            focusSetIndex = exercises[nextEx].sets.firstIndex { $0.isPending } ?? 0
            return
        }

        // Nothing pending ahead — fall back to the original positional step so
        // the cursor still moves when the lifter is reviewing a finished
        // workout rather than logging one.
        if focusSetIndex + 1 < ex.sets.count {
            focusSetIndex += 1
            return
        }
        if focusExerciseIndex + 1 < exercises.count {
            focusExerciseIndex += 1
            focusSetIndex = 0
        }
    }

    func focusPreviousExercise() {
        guard focusExerciseIndex > 0 else { return }
        focusExerciseIndex -= 1
        focusSetIndex = 0
    }

    func focusNextExercise() {
        guard focusExerciseIndex + 1 < exercises.count else { return }
        focusExerciseIndex += 1
        focusSetIndex = 0
    }

    /// Jumps straight to an exercise by position.
    ///
    /// Used by the watch's plan screen, where the lifter picks the exercise
    /// they want rather than stepping to it. Bounds-checked rather than
    /// trusting the index: it arrives over Bluetooth from a watch whose copy of
    /// the plan may be a message or two behind, and an out-of-range jump would
    /// trap on the array.
    func focusExercise(at index: Int) {
        guard exercises.indices.contains(index) else { return }
        focusExerciseIndex = index
        focusSetIndex = 0
    }

    // MARK: - Current-Exercise Pill Accessors (#253)
    //
    // These additive computed properties drive the persistent "current exercise"
    // pill in `ActiveWorkoutView`. They never mutate state and are safe to call
    // even when `focusExerciseIndex` is out of bounds.

    /// Name of the exercise currently in focus, or `nil` when there is no valid focus.
    var currentExerciseName: String? {
        focusExercise?.exercise.name
    }

    /// 1-based set number of the focused set, clamped to `[1, totalSets]`.
    /// Returns `1` when there is no focused exercise (caller should branch on `currentExerciseName`).
    var currentSetNumber: Int {
        let total = currentExerciseTotalSets
        guard total > 0 else { return 1 }
        return min(max(focusSetIndex + 1, 1), total)
    }

    /// Total number of sets in the focused exercise. `0` when no exercise in focus.
    var currentExerciseTotalSets: Int {
        focusExercise?.sets.count ?? 0
    }

    /// Free navigation jump used by the exercise-jumper sheet (#253).
    ///
    /// Distinct from `moveToExercise(index:)`, which is part of the post-set
    /// transition-card flow. `jumpToExercise` deliberately does NOT toggle
    /// `showExerciseTransition` — the user is mid-workout and explicitly chose
    /// to switch exercises, not completing one.
    func jumpToExercise(index: Int) {
        guard exercises.indices.contains(index) else { return }
        focusExerciseIndex = index
        // Land on the first incomplete set; fall back to set 0 when fully complete.
        if let setIdx = exercises[index].sets.firstIndex(where: { $0.isPending }) {
            focusSetIndex = setIdx
        } else {
            focusSetIndex = 0
        }
    }

    // MARK: - Cursor

    /// Moves the workout cursor — the single "where am I" position shared by
    /// list mode and focus mode.
    ///
    /// `focusExerciseIndex`/`focusSetIndex` used to be read only by focus mode,
    /// while list mode derived its own highlight from the first incomplete set
    /// per card. The two drifted, so zooming in from the list landed somewhere
    /// the lifter hadn't been. Every list-mode interaction (tapping a row,
    /// focusing a field, completing a set) now routes through here, which makes
    /// entering focus a pure resume with nothing to ask about.
    func setCursor(exercise: Int, set: Int) {
        guard exercises.indices.contains(exercise),
              exercises[exercise].sets.indices.contains(set) else { return }
        guard focusExerciseIndex != exercise || focusSetIndex != set else { return }
        focusExerciseIndex = exercise
        focusSetIndex = set
    }

    // MARK: - Skip

    /// Toggles "I'm not doing this set".
    ///
    /// A skipped set is resolved, not outstanding: `isPending` goes false, so
    /// the exercise can complete and the flow advances past it. Skipped sets
    /// are dropped at save (`finishWorkout` keeps only completed ones), so
    /// nothing about this reaches the backend.
    func toggleSkip(exerciseIndex: Int, setIndex: Int) {
        guard exercises.indices.contains(exerciseIndex),
              exercises[exerciseIndex].sets.indices.contains(setIndex) else { return }

        let wasSkipped = exercises[exerciseIndex].sets[setIndex].isSkipped
        if wasSkipped {
            exercises[exerciseIndex].sets[setIndex].skippedAt = nil
        } else {
            exercises[exerciseIndex].sets[setIndex].skippedAt = Date()
            // Skipping never leaves a set half-logged as complete.
            exercises[exerciseIndex].sets[setIndex].completedAt = Date.distantPast
            exercises[exerciseIndex].sets[setIndex].isPersonalRecord = false

            // Don't strand the cursor on a set the lifter just dismissed.
            if focusExerciseIndex == exerciseIndex && focusSetIndex == setIndex {
                focusAdvance()
            }
        }

        updateLiveActivity()
        saveActiveSession(force: true)
    }

    /// Sync focus indices to the first incomplete exercise/set. Called when entering focus mode from list mode.
    func syncFocusToCurrentExercise() {
        // Find first exercise with an incomplete set
        for (exIdx, ex) in exercises.enumerated() {
            if let setIdx = ex.sets.firstIndex(where: { $0.isPending }) {
                focusExerciseIndex = exIdx
                focusSetIndex = setIdx
                return
            }
        }
        // All done — point to last exercise, last set
        if let last = exercises.indices.last {
            focusExerciseIndex = last
            focusSetIndex = max(exercises[last].sets.count - 1, 0)
        }
    }

    /// Complete the focused set and auto-advance.
    ///
    /// `completeSet` now owns cursor advancement for both presentations, so it
    /// has usually already moved us — either to a superset sibling (the
    /// alternate exercise in an A/B group) or to the next set still owed. The
    /// guard stays because advancing twice would skip the set the lifter is
    /// actually supposed to do next (#402); it only fires in the edge case
    /// where `completeSet` left the cursor untouched (e.g. toggling a set back
    /// off, or completing a set that isn't the cursor).
    func completeFocusedSet() {
        let priorEx = focusExerciseIndex
        let priorSet = focusSetIndex
        completeSet(exerciseIndex: focusExerciseIndex, setIndex: focusSetIndex)

        let cursorAlreadyMoved =
            focusExerciseIndex != priorEx || focusSetIndex != priorSet
        if !cursorAlreadyMoved {
            focusAdvance()
        }
    }

    /// Watch-triggered "Done Set". Marks the currently focused set complete
    /// **idempotently** — if the set is already complete (e.g. WCSession
    /// delivered the same message twice via both `sendMessage` and the
    /// `transferUserInfo` fallback), this is a no-op. Without this guard,
    /// `completeSet` would toggle the set OFF on the duplicate event.
    ///
    /// Wired from `WatchSyncService.onDoneSetReceived` in `XomFitApp`.
    func completeFocusedSetFromWatch() {
        // Bail when no active session or focus is out of bounds — the watch
        // can race ahead of iOS state on cold launch.
        guard isActive else { return }
        guard exercises.indices.contains(focusExerciseIndex) else { return }
        let ex = exercises[focusExerciseIndex]
        guard ex.sets.indices.contains(focusSetIndex) else { return }

        // Idempotent: only complete if currently incomplete. Skip toggle-off.
        guard ex.sets[focusSetIndex].completedAt == Date.distantPast else { return }

        Haptics.success()
        let priorEx = focusExerciseIndex
        let priorSet = focusSetIndex
        completeSet(exerciseIndex: focusExerciseIndex, setIndex: focusSetIndex)
        // Same cursor guard as `completeFocusedSet()` (#402).
        let supersetAdvanced =
            focusExerciseIndex != priorEx || focusSetIndex != priorSet
        if !supersetAdvanced {
            focusAdvance()
        }
    }

    // MARK: - Exercise Transition Actions

    func addAnotherSet() {
        addSet(to: completedExerciseIndex)
        // Always advance focus to the newly added set — previously this was guarded
        // by `focusMode`, which left list-mode focus stuck on the finished set (#387).
        guard exercises.indices.contains(completedExerciseIndex) else {
            showExerciseTransition = false
            return
        }
        focusExerciseIndex = completedExerciseIndex
        focusSetIndex = max(exercises[completedExerciseIndex].sets.count - 1, 0)
        showExerciseTransition = false
    }

    /// Chain a drop set off the just-completed exercise's last set and advance focus
    /// to it. Used by the post-set "Add Drop Set" action on the transition card (#387).
    func addDropSetFromTransition() {
        guard exercises.indices.contains(completedExerciseIndex) else { return }
        let parentIndex = max(exercises[completedExerciseIndex].sets.count - 1, 0)
        addDropSet(exerciseIndex: completedExerciseIndex, parentSetIndex: parentIndex)
        // The new drop set is inserted at parentIndex + 1 (see `addDropSet`).
        let newSetIndex = min(parentIndex + 1, max(exercises[completedExerciseIndex].sets.count - 1, 0))
        focusExerciseIndex = completedExerciseIndex
        focusSetIndex = newSetIndex
        showExerciseTransition = false
    }

    /// Convenience used by the transition card's "Next Exercise" button (#387).
    /// Falls back to dismissing the card if no next exercise is available.
    func moveToNextExerciseFromTransition() {
        if let idx = nextExerciseIndex {
            moveToExercise(index: idx)
        } else {
            dismissTransition()
        }
    }

    func moveToExercise(index: Int) {
        // The cursor is shared with list mode now, so it moves regardless of
        // which presentation the lifter is in — previously this was guarded by
        // `focusMode` and left the list highlight stranded on the old exercise.
        guard exercises.indices.contains(index) else {
            showExerciseTransition = false
            return
        }
        focusExerciseIndex = index
        focusSetIndex = exercises[index].sets.firstIndex { $0.isPending } ?? 0
        showExerciseTransition = false
    }

    func dismissTransition() {
        showExerciseTransition = false
    }

    // MARK: - Soundtrack curation (#387)

    /// Merged snapshot of (Apple Music + Spotify + manual + pre-quit
    /// persisted) tracks, minus anything the user removed in the finish sheet.
    /// Sorted by capture time so the order reflects play order across sources.
    /// Deduped by track id so a song that was captured pre-quit AND is still
    /// playing post-restore only appears once.
    var curatedTracksSnapshot: [WorkoutTrack] {
        let apple = NowPlayingService.shared.capturedTracksSnapshot()
        let spotify = SpotifyNowPlayingService.shared.capturedTracksSnapshot()
        let raw = apple + spotify + manualTracks + persistedCapturedTracks
        var seen = Set<UUID>()
        let deduped = raw.filter { track in
            guard !removedTrackIDs.contains(track.id) else { return false }
            return seen.insert(track.id).inserted
        }
        return deduped.sorted { $0.capturedAt < $1.capturedAt }
    }

    /// Append a manually-entered track. Trims whitespace, drops empty titles.
    func addManualTrack(title: String, artist: String?) {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }
        let trimmedArtist = artist?.trimmingCharacters(in: .whitespacesAndNewlines)
        let track = WorkoutTrack(
            title: trimmedTitle,
            artist: (trimmedArtist?.isEmpty == false) ? trimmedArtist : nil,
            album: nil,
            capturedAt: Date(),
            sourceApp: "Manual"
        )
        manualTracks.append(track)
    }

    /// Remove a track from the curated soundtrack. Captured tracks are filtered out
    /// at finish-time via `removedTrackIDs`; manual tracks are also dropped from
    /// the local array so they don't get re-merged.
    func removeCapturedTrack(id: UUID) {
        removedTrackIDs.insert(id)
        manualTracks.removeAll { $0.id == id }
    }

    // MARK: - Rest Timer

    /// When the current rest ends. The countdown is derived from this rather
    /// than decremented per tick, because ticks stop while the app is suspended
    /// or the main run loop is busy — counting them is how the timer used to
    /// fall behind and resume from a stale value. Persisted, so a relaunch
    /// picks the rest back up.
    private(set) var restEndDate: Date?

    /// Drives the rest countdown and the watch pushes once a second.
    ///
    /// This used to live on `ActiveWorkoutView`, so it stopped the moment the
    /// lifter looked at any other screen — the watch then showed whatever it
    /// was last told, which is why its numbers lagged the phone. The workout
    /// outlives any one view, so its clock has to as well.
    private var sessionTicker: Timer?

    /// Keeps the app running once the phone locks, so the ticker above keeps
    /// firing and Garmin messages keep arriving (#519). Started and ended with
    /// the ticker, since keeping the ticker alive is its whole job.
    var keepAlive: WorkoutKeepAlive = PhoneWorkoutSession.shared

    /// Whole second the countdown haptic last fired for, or nil when nothing has
    /// fired for the current rest period. `0` means the end-of-rest alarm has
    /// already played.
    ///
    /// Tracking the *second* rather than a bare `didFire` flag matters because
    /// `restTimeRemaining` doesn't move one second at a time: the first tick
    /// after a suspension jumps by however long the app was away, and
    /// `extendRestTimer` pushes it back up. Keying off the second makes both
    /// safe — a jump from 5 to 1 fires once for 1 rather than five times or not
    /// at all, and +30s naturally re-arms the countdown.
    private var lastRestHapticSecond: Int?

    /// Starts the rest timer using the per-exercise override when set, otherwise falls
    /// back to the global default. Reading the override at fire-time means edits to
    /// a pill mid-workout take effect on the very next set.
    func startRestTimer(for exerciseIndex: Int) {
        let override = exercises.indices.contains(exerciseIndex)
            ? exercises[exerciseIndex].restSeconds
            : nil
        let duration = Double(override ?? Int(defaultRestDuration))
        guard duration > 0 else { return }
        restDuration = duration
        restTimeRemaining = duration
        isRestTimerActive = true
        // Expanded in focus mode, compact in the list.
        //
        // Both used to start compact, because expanded meant a docked inset
        // that shoved the exercise list off-screen after every set. That is
        // still true of the list — but in focus mode expanded now means the
        // full-screen countdown, which is the whole point of finishing a set
        // there. Starting minimized meant that screen could never appear on its
        // own.
        isRestTimerMinimized = !focusMode
        restEndDate = Date().addingTimeInterval(duration)
        lastRestHapticSecond = nil
        updateLiveActivity()

        // Schedule a local "rest done" notification keyed by workoutId (#369).
        // The "rest-{workoutId}" identifier means a later start (e.g. user
        // skips and starts a new rest immediately) replaces any prior pending
        // notification — no duplicates queued.
        NotificationService.shared.scheduleRestTimerNotification(
            workoutId: workoutId,
            duration: duration
        )
        saveActiveSession(force: true)
    }

    /// Skipped while paused — the countdown is frozen and `restEndDate` moves on resume.
    func tickRestTimer(now: Date = Date()) {
        guard isRestTimerActive, !isPaused, let restEndDate else { return }
        restTimeRemaining = restEndDate.timeIntervalSince(now)
        fireRestCountdownHapticIfNeeded()
    }

    /// Ticks the wrist/phone for each of the final `restHapticLeadInSeconds`, then
    /// plays the three-second alarm once at zero.
    ///
    /// The first tick after returning from the background can jump straight
    /// past zero, and still gets the alarm rather than silently skipping it.
    private func fireRestCountdownHapticIfNeeded() {
        guard isRestTimerActive, !isPaused else { return }
        // Only the phone's own buzz is gated here. The wrist decides for itself
        // from the flag in the state payload, because a watch counting down
        // locally is steadier than one waiting on a message every second.
        guard NotificationService.shared.phoneHapticsEnabled else { return }

        if restTimeRemaining <= 0 {
            guard lastRestHapticSecond != 0 else { return }
            lastRestHapticSecond = 0
            Haptics.restAlarm()
            return
        }

        // `ceil` so 4.2s remaining is "5 seconds left", matching what the bar reads.
        let second = Int(ceil(restTimeRemaining))
        guard second <= Self.restHapticLeadInSeconds else { return }
        guard lastRestHapticSecond != second else { return }
        lastRestHapticSecond = second
        Haptics.restCountdownTick()
    }

    /// How many seconds of countdown ticks precede the end-of-rest alarm.
    static let restHapticLeadInSeconds = 5

    func skipRestTimer() {
        restTimeRemaining = 0
        isRestTimerActive = false
        restEndDate = nil
        lastRestHapticSecond = nil
        // Reset minimize state so the next rest period always starts fullscreen.
        isRestTimerMinimized = false
        updateLiveActivity()
        // Cancel any pending local "rest done" notification (#369). Safe to call
        // when none is pending — also clears delivered notifications if the user
        // skipped after the timer naturally fired in the background.
        NotificationService.shared.cancelRestTimerNotification(workoutId: workoutId)
        saveActiveSession(force: true)
    }

    func extendRestTimer(_ seconds: Double = 30) {
        guard isRestTimerActive, let end = restEndDate else { return }
        restEndDate = end.addingTimeInterval(seconds)
        restTimeRemaining += seconds
        restDuration += seconds
        // Move the background alerts with it. They used to stay where they
        // were, so +30s announced "rest's up" thirty seconds early and then
        // said nothing at the actual end. Paused has nothing pending; resume
        // schedules it.
        if !isPaused {
            NotificationService.shared.rescheduleRestTimerNotification(
                workoutId: workoutId, remaining: restTimeRemaining
            )
        }
        // +30s from an already-elapsed timer must be able to alarm again.
        lastRestHapticSecond = nil
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    // MARK: - Pause / Resume

    /// Freeze (or resume) the elapsed-time counter and the rest-timer countdown without
    /// ending the workout. Pause state is in-memory only — not persisted.
    func togglePause() {
        if isPaused {
            // Resume: account for the time spent paused
            if let pausedAt {
                let pausedFor = Date().timeIntervalSince(pausedAt)
                totalPausedDuration += pausedFor

                if let end = restEndDate {
                    restEndDate = end.addingTimeInterval(pausedFor)
                }
            }
            pausedAt = nil
            isPaused = false
            keepAlive.resume()
            if isRestTimerActive, restTimeRemaining > 0 {
                NotificationService.shared.rescheduleRestTimerNotification(
                    workoutId: workoutId, remaining: restTimeRemaining
                )
            }
        } else {
            // Pause
            pausedAt = Date()
            isPaused = true
            keepAlive.pause()
            // A paused rest must not announce itself as done.
            NotificationService.shared.cancelRestTimerNotification(workoutId: workoutId)
        }
        updateLiveActivity()
        saveActiveSession(force: true)
    }

    // MARK: - PR Detection

    // MARK: - Celebrations

    /// Shows a celebration, resolving it against whatever is already on screen.
    ///
    /// The rules exist because a tier-up and the PR that caused it fire from the
    /// same set. Crossing a tier requires a new best e1RM, which *is* a PR, so
    /// naively showing both would double-banner nearly every tier-up.
    ///
    ///   * A tier-up replaces a PR banner for the same lift — same moment, told
    ///     better.
    ///   * A PR is dropped when a tier-up for that lift is already showing,
    ///     which covers the PR check finishing after the tier check.
    ///   * Otherwise the higher-ranked celebration wins and the loser is
    ///     dropped, not queued. Two banners back-to-back mid-set is noise.
    func present(_ celebration: Celebration) {
        if let active = activeCelebration {
            // Same lift: the tier-up is the better telling of the same moment.
            if active.exerciseId == celebration.exerciseId {
                guard celebration.rank > active.rank else { return }
            } else if celebration.rank < active.rank {
                return
            }
        }

        activeCelebration = celebration

        switch celebration {
        case .tierUp:         Haptics.workoutComplete()
        case .personalRecord: Haptics.prCelebration()
        }
    }

    func dismissCelebration() {
        activeCelebration = nil
    }

    /// Records the tier this set puts the lifter at and celebrates a promotion.
    ///
    /// Called synchronously from `completeSet` rather than off the back of the
    /// PR check: ranking is local arithmetic, so it needs no network, and firing
    /// it first means the tier-up is already on screen when the slower PR
    /// response lands and gets absorbed by `present(_:)`.
    private func checkForTierUp(set: WorkoutSet, loggedExercise: WorkoutExercise) {
        guard set.reps > 0, set.weight > 0 else { return }

        let exerciseId = loggedExercise.exercise.id
        guard let rank = StrengthLevelService.shared.rank(
            exerciseId: exerciseId,
            weight: set.weight,
            reps: set.reps,
            weightMode: set.weightMode
        ), rank.tier != .unranked else { return }

        guard let promotion = TierProgressStore.record(rank.tier, for: exerciseId) else { return }

        sessionTierUps.append(
            WorkoutSummary.TierUp(exerciseName: loggedExercise.exercise.name, tier: promotion)
        )
        present(.tierUp(
            exerciseId: exerciseId,
            exerciseName: loggedExercise.exercise.name,
            tier: promotion
        ))

        // The banner is transient and easy to miss mid-set; the inbox entry is
        // the record the lifter can go back and find. Mirrors what the PR path
        // does for the same reason.
        NotificationService.shared.addNotification(
            AppNotification(
                type: .newPR,
                title: "\(promotion.displayName) unlocked",
                body: "\(loggedExercise.exercise.name) — \(promotion.blurb)",
                targetId: exerciseId
            )
        )
    }

    private func checkForPR(
        set: WorkoutSet,
        loggedExercise: WorkoutExercise,
        exerciseIndex: Int,
        setIndex: Int
    ) async {
        guard !activeUserId.isEmpty, set.reps > 0, set.weight > 0 else { return }

        let result: PRResult
        do {
            // Variant details ride along so a rope pushdown record does not
            // compete with a straight-bar one.
            result = try await PRService.shared.checkForPR(
                exerciseId: loggedExercise.exercise.id,
                exerciseName: loggedExercise.exercise.name,
                weight: set.weight,
                reps: set.reps,
                userId: activeUserId,
                weightMode: set.weightMode,
                grip: loggedExercise.selectedGrip,
                attachment: loggedExercise.selectedAttachment,
                position: loggedExercise.selectedPosition,
                laterality: loggedExercise.selectedLaterality,
                workoutId: workoutId
            )
        } catch {
            // Never blocks finishing a workout, but no longer disappears either:
            // the old implementation returned nil on any error, which is how a
            // hard schema mismatch went unnoticed long enough to lose every PR
            // the app has ever detected.
            print("[PRService] PR check failed for \(loggedExercise.exercise.name): \(error)")
            return
        }

        guard let headline = result.headline else { return }

        // Mark the set as a PR in the local state
        if exercises.indices.contains(exerciseIndex),
           exercises[exerciseIndex].sets.indices.contains(setIndex) {
            exercises[exerciseIndex].sets[setIndex].isPersonalRecord = true
        }

        // Trigger the celebration banner
        newPR = headline
        sessionPRs.append(headline)
        present(.personalRecord(headline))

        // Also drop it in the inbox. The celebration banner is transient and is
        // easy to miss mid-set, and the backend push for this only reaches the
        // device once notify_user is configured — the inbox entry is the one
        // record of the PR the user can always go back and find.
        NotificationService.shared.addNotification(
            AppNotification(
                type: .newPR,
                title: "New Personal Record",
                body: prNotificationBody(for: headline),
                targetId: headline.id
            )
        )
    }

    /// "Bench Press · Rope — 225 x 5 (up from 215)". Falls back to a first-record
    /// phrasing when there is nothing to compare against.
    private func prNotificationBody(for record: PersonalRecord) -> String {
        let lift = record.displayName
        let effort = "\(record.weight.formattedWeight) × \(record.reps)"
        guard let previous = record.previousBest else {
            return "First record on \(lift) — \(effort)"
        }
        return "\(lift) — \(effort) (up from \(previous.formattedWeight))"
    }

    // MARK: - Live Activity

    private func startLiveActivity() {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }

        // End any stale activities to prevent stacking (e.g. cancel + restart)
        for activity in Activity<XomfitWidgetAttributes>.activities {
            let finalState = XomfitWidgetAttributes.ContentState(
                elapsedSeconds: 0,
                completedSets: 0,
                totalSets: 0,
                currentExercise: "Ended",
                totalExercises: 0
            )
            Task { await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .immediate) }
        }

        let attributes = XomfitWidgetAttributes(
            workoutName: workoutName,
            startTime: startTime
        )
        let state = XomfitWidgetAttributes.ContentState(
            elapsedSeconds: 0,
            completedSets: completedSets,
            totalSets: totalSets,
            currentExercise: exercises.first?.exercise.name ?? "Warming up",
            totalExercises: exercises.count
        )

        do {
            liveActivity = try Activity.request(
                attributes: attributes,
                content: .init(state: state, staleDate: nil),
                pushType: nil
            )
        } catch {
            print("[LiveActivity] Failed to start: \(error)")
        }
    }

    /// When the current rest period ends, or nil if it is not counting.
    ///
    /// Both watches and the Live Activity render from an absolute end date
    /// rather than a remaining count, so they stay right between pushes. Paused
    /// returns nil deliberately: a frozen countdown is shown as a static pill,
    /// not a timer that has stopped moving for no visible reason.
    ///
    /// `nonisolated` and taking `now` so the arithmetic is testable without a
    /// running workout or a hop to the main actor. It touches no state.
    nonisolated static func restEnd(
        isResting: Bool, remaining: TimeInterval, isPaused: Bool,
        now: Date = Date()
    ) -> Date? {
        guard isResting, remaining > 0, !isPaused else { return nil }
        return now.addingTimeInterval(remaining)
    }

    /// Pushes the current snapshot to the Live Activity and to both watches.
    ///
    /// The watch broadcast used to sit in here *after*
    /// `guard let activity = liveActivity`, so whenever no Live Activity
    /// existed — disabled in Settings, `Activity.request` threw, or the workout
    /// had already cleared it — neither watch received anything at all. Only
    /// the Live Activity update depends on there being a Live Activity.
    private func updateLiveActivity() {
        let currentExName = exercises.first(where: { ex in
            ex.sets.contains(where: { $0.isPending })
        })?.exercise.name ?? "Finishing up"

        // While paused, suppress restEndDate so the widget renders a static "Paused" pill
        // instead of an active countdown.
        let restEnd = Self.restEnd(
            isResting: isRestTimerActive,
            remaining: restTimeRemaining,
            isPaused: isPaused
        )

        let overtime = isRestTimerActive && restTimeRemaining <= 0 && !isPaused

        let state = XomfitWidgetAttributes.ContentState(
            elapsedSeconds: Int(duration),
            completedSets: completedSets,
            totalSets: totalSets,
            currentExercise: currentExName,
            totalExercises: exercises.count,
            isResting: isRestTimerActive,
            restTimeRemaining: Int(self.restTimeRemaining),
            restEndDate: restEnd,
            isOvertime: overtime,
            isPaused: isPaused
        )

        if let activity = liveActivity {
            Task {
                await activity.update(.init(state: state, staleDate: nil))
            }
        }

        pushToWatches(currentExercise: currentExName, restEnd: restEnd)
    }

    /// Sends the current snapshot to both watches.
    ///
    /// Separate from the Live Activity, and unthrottled. A Live Activity draws
    /// a self-updating timer so it only needs state transitions; the Garmin
    /// draws exactly the number it was last handed, so the same 5s throttle
    /// made its countdown skip in five-second steps.
    private func pushToWatches(currentExercise: String, restEnd: Date?) {
        let detail = garminDetail()
        let watchState = WatchWorkoutState(
            workoutName: workoutName,
            currentExercise: currentExercise,
            setNumber: currentSetNumber,
            totalSets: currentExerciseTotalSets,
            isResting: isRestTimerActive,
            restEndDate: restEnd,
            isPaused: isPaused,
            elapsedSeconds: Int(duration),
            reps: detail.reps,
            weight: detail.weight.map(Double.init),
            upNext: detail.upNext,
            tips: detail.tips,
            // The same plan the Garmin gets, so both watches can show the whole
            // session and jump around it rather than only what is next.
            plan: detail.plan.map {
                WatchWorkoutState.PlanRow(name: $0.name, done: $0.done, total: $0.total)
            },
            currentIndex: detail.currentIndex,
            wristHaptics: NotificationService.shared.wristHapticsEnabled
        )
        WatchSyncService.shared.send(state: watchState)
        // Same snapshot to the Garmin, plus the extras only that watch shows.
        // The shared wire format is why this is a second call and not a second
        // model.
        GarminSyncService.shared.send(state: watchState, detail: detail)
    }

    /// The parts of the workout only the Garmin app displays.
    ///
    /// Assembled here rather than in the service because it needs the exercise
    /// list and the set cursor, and the service deliberately does not reach into
    /// the view model.
    private func garminDetail() -> WatchWorkoutDetail {
        let set = focusSet
        // The exercise's own tips, not `ExerciseInstructionLibrary`.
        //
        // That library holds hand-written guidance for 10 of 194 exercises, so
        // the watch showed "no cue for this lift" 95% of the time. `tips` is on
        // every exercise and is already the right shape for a wrist: short
        // imperative phrases — "Retract shoulder blades", "Feet flat on floor" —
        // rather than sentences that run off a round screen.
        let cues = Array((focusExercise?.exercise.tips ?? []).prefix(3))

        let upcoming = exercises.indices
            .filter { $0 > focusExerciseIndex && exercises[$0].sets.contains { $0.isPending } }
            .map { exercises[$0].exercise.name }

        // The whole session, not just what is left. The watch's plan screen
        // answers "how much is done" as well as "what is next", which the
        // upcoming-only list could not.
        let plan = exercises.map { exercise in
            WatchWorkoutDetail.PlanRow(
                name: exercise.exercise.name,
                // Resolved sets, not completed ones: a skipped set is decided,
                // and a progress bar that never fills because of one skip is
                // wrong about the thing it exists to show.
                done: exercise.sets.filter { !$0.isPending }.count,
                total: exercise.sets.count
            )
        }

        // Prime mover first, matching how the phone's diagram reads it.
        // `muscleGroups` is ordered prime-mover-first across ExerciseDatabase;
        // there is no explicit primary flag on the model.
        let muscles = focusExercise?.exercise.muscleGroups ?? []
        let primaryMuscle = muscles.first?.displayName
        let supporting = muscles.dropFirst().map(\.displayName)

        let previous = previousSet(exerciseIndex: focusExerciseIndex, setIndex: focusSetIndex)

        return WatchWorkoutDetail(
            reps: set.map { $0.reps },
            weight: set.map { Int($0.weight.rounded()) },
            prevReps: previous.map { $0.reps },
            prevWeight: previous.map { Int($0.weight.rounded()) },
            restTotal: isRestTimerActive ? Int(restDuration.rounded()) : nil,
            upNext: upcoming,
            tips: cues,
            primaryMuscle: primaryMuscle,
            // Joined here rather than on the watch: nil when there is nothing
            // to say, so the device can skip the row instead of drawing a label
            // with an empty value after it.
            supportingMuscles: supporting.isEmpty ? nil : supporting.joined(separator: ", "),
            plan: plan,
            currentIndex: exercises.indices.contains(focusExerciseIndex) ? focusExerciseIndex : nil
        )
    }

    /// Records a set logged from the watch with the numbers actually lifted,
    /// then completes it — which starts rest through the normal path.
    ///
    /// One call because it is one action to the lifter. Adjusting the target and
    /// then separately saying "done" is two round trips over Bluetooth for
    /// something that happens between every set.
    func logSetFromWatch(weight: Int?, reps: Int?) {
        guard isActive,
              exercises.indices.contains(focusExerciseIndex),
              exercises[focusExerciseIndex].sets.indices.contains(focusSetIndex)
        else { return }

        let current = exercises[focusExerciseIndex].sets[focusSetIndex]
        updateSet(
            exerciseIndex: focusExerciseIndex,
            setIndex: focusSetIndex,
            weight: weight.map(Double.init) ?? current.weight,
            reps: reps ?? current.reps
        )

        // Idempotent per set, same as the Apple Watch path: Bluetooth can
        // deliver twice, and completing an already-complete set would toggle it
        // back off.
        completeFocusedSetFromWatch()
    }

    /// Applies a set adjustment made on the Garmin.
    ///
    /// Either field can be absent — the watch edits one at a time — so the other
    /// keeps whatever the set already had.
    func adjustFocusedSetFromWatch(reps: Int?, weight: Int?) {
        guard isActive,
              exercises.indices.contains(focusExerciseIndex),
              exercises[focusExerciseIndex].sets.indices.contains(focusSetIndex)
        else { return }

        let current = exercises[focusExerciseIndex].sets[focusSetIndex]
        updateSet(
            exerciseIndex: focusExerciseIndex,
            setIndex: focusSetIndex,
            weight: weight.map(Double.init) ?? current.weight,
            reps: reps ?? current.reps
        )
        saveActiveSession(force: true)
    }

    private func endLiveActivity() {
        stopSessionTicker()

        // Both watches first, and outside the guard below. They are not the
        // Live Activity's business, and hanging this off it meant a lifter with
        // Live Activities disabled left the watch running a workout that had
        // already finished.
        WatchSyncService.shared.sendWorkoutEnded()
        GarminSyncService.shared.sendWorkoutEnded()

        guard let activity = liveActivity else { return }
        let finalState = XomfitWidgetAttributes.ContentState(
            elapsedSeconds: Int(duration),
            completedSets: completedSets,
            totalSets: totalSets,
            currentExercise: "Workout Complete",
            totalExercises: exercises.count
        )
        Task {
            await activity.end(.init(state: finalState, staleDate: nil), dismissalPolicy: .after(.now + 5))
        }
        liveActivity = nil
    }

    func tickLiveActivity() {
        liveActivityUpdateCounter += 1

        // The watches get every tick. They draw the number they were last
        // handed, so anything slower than once a second is a countdown that
        // visibly skips.
        pushToWatches(
            currentExercise: exercises.first(where: { ex in
                ex.sets.contains(where: { $0.isPending })
            })?.exercise.name ?? "Finishing up",
            restEnd: Self.restEnd(
                isResting: isRestTimerActive,
                remaining: restTimeRemaining,
                isPaused: isPaused
            )
        )

        // The Live Activity keeps the throttle: its timer display updates
        // itself, so it only needs state transitions.
        let interval = isRestTimerActive ? 5 : 30
        if liveActivityUpdateCounter % interval == 0 {
            updateLiveActivity()
            // Piggy-back a throttled session snapshot so a force-quit can recover
            // even when the user hasn't logged a set in a while (#399).
            saveActiveSession()
        }
    }

    // MARK: - Active Session Persistence (#399)
    //
    // Keep a single in-flight workout serialized to UserDefaults so a force-quit
    // (or OS-initiated kill) can be recovered on next launch. We snapshot every
    // meaningful state change (set complete, exercise add/remove, focus jump,
    // pause toggle, …) — small writes, no async hop. The restore alert in
    // `XomfitApp` reads `peekSavedWorkoutId() != nil` to decide whether to ask.

    nonisolated private static let savedSessionKey = "xomfit_active_session_v1"

    /// Bumped on every schema breakage so we don't try to decode a v1 blob into v2.
    private static let savedSessionSchemaVersion = 1

    /// Auto-save throttling — coalesce rapid mutations (e.g. tickRestTimer ticks
    /// don't write every frame). 1 second is short enough that a force-quit
    /// loses at most one second of work but doesn't thrash UserDefaults.
    private var lastPersistAt: Date = .distantPast
    private static let persistMinInterval: TimeInterval = 1.0

    /// Snapshot of the in-progress workout. Restricted to JSON-friendly types so
    /// the whole struct round-trips through `JSONEncoder`/`JSONDecoder`. New
    /// fields must default to backwards-compatible values.
    ///
    /// Custom `init(from:)` so additive fields decode `nil`/default values
    /// against older saved blobs without forcing a `schemaVersion` bump (which
    /// would drop every in-flight session on upgrade).
    struct PersistedSession: Codable {
        var schemaVersion: Int
        var workoutId: String
        var workoutName: String
        var exercises: [WorkoutExercise]
        var startTime: Date
        var savedAt: Date
        var totalPausedDuration: TimeInterval
        var defaultRestDuration: Double
        var focusExerciseIndex: Int
        var focusSetIndex: Int
        var kind: WorkoutKind
        var durationGoalMinutes: Int?
        var roundsGoal: Int?
        var location: String
        var rating: Int
        var activeUserId: String

        // MARK: - Soundtrack persistence (#411 follow-up)
        //
        // Captured + manual + featured + share state must round-trip across a
        // force-quit. Captured tracks are snapshotted from the per-source
        // services at save time because those services reset on `startCapture`
        // — losing the songs that played BEFORE the quit otherwise.

        var capturedTracks: [WorkoutTrack]
        var manualTracks: [WorkoutTrack]
        var removedTrackIDs: [UUID]
        var featuredTrackId: UUID?
        var shareFullSoundtrack: Bool
        var detailedRatings: WorkoutRatings
        var restEndDate: Date?
        var restDuration: Double

        enum CodingKeys: String, CodingKey {
            case schemaVersion, workoutId, workoutName, exercises, startTime, savedAt
            case totalPausedDuration, defaultRestDuration, focusExerciseIndex, focusSetIndex
            case kind, durationGoalMinutes, roundsGoal, location, rating, activeUserId
            case capturedTracks, manualTracks, removedTrackIDs, featuredTrackId, shareFullSoundtrack
            case detailedRatings, restEndDate, restDuration
        }

        init(
            schemaVersion: Int,
            workoutId: String,
            workoutName: String,
            exercises: [WorkoutExercise],
            startTime: Date,
            savedAt: Date,
            totalPausedDuration: TimeInterval,
            defaultRestDuration: Double,
            focusExerciseIndex: Int,
            focusSetIndex: Int,
            kind: WorkoutKind,
            durationGoalMinutes: Int?,
            roundsGoal: Int?,
            location: String,
            rating: Int,
            activeUserId: String,
            capturedTracks: [WorkoutTrack] = [],
            manualTracks: [WorkoutTrack] = [],
            removedTrackIDs: [UUID] = [],
            featuredTrackId: UUID? = nil,
            shareFullSoundtrack: Bool = true,
            detailedRatings: WorkoutRatings = .empty,
            restEndDate: Date? = nil,
            restDuration: Double = 0
        ) {
            self.schemaVersion = schemaVersion
            self.workoutId = workoutId
            self.workoutName = workoutName
            self.exercises = exercises
            self.startTime = startTime
            self.savedAt = savedAt
            self.totalPausedDuration = totalPausedDuration
            self.defaultRestDuration = defaultRestDuration
            self.focusExerciseIndex = focusExerciseIndex
            self.focusSetIndex = focusSetIndex
            self.kind = kind
            self.durationGoalMinutes = durationGoalMinutes
            self.roundsGoal = roundsGoal
            self.location = location
            self.rating = rating
            self.activeUserId = activeUserId
            self.capturedTracks = capturedTracks
            self.manualTracks = manualTracks
            self.removedTrackIDs = removedTrackIDs
            self.featuredTrackId = featuredTrackId
            self.shareFullSoundtrack = shareFullSoundtrack
            self.detailedRatings = detailedRatings
            self.restEndDate = restEndDate
            self.restDuration = restDuration
        }

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            schemaVersion = try c.decode(Int.self, forKey: .schemaVersion)
            workoutId = try c.decode(String.self, forKey: .workoutId)
            workoutName = try c.decode(String.self, forKey: .workoutName)
            exercises = try c.decode([WorkoutExercise].self, forKey: .exercises)
            startTime = try c.decode(Date.self, forKey: .startTime)
            savedAt = try c.decode(Date.self, forKey: .savedAt)
            totalPausedDuration = try c.decode(TimeInterval.self, forKey: .totalPausedDuration)
            defaultRestDuration = try c.decode(Double.self, forKey: .defaultRestDuration)
            focusExerciseIndex = try c.decode(Int.self, forKey: .focusExerciseIndex)
            focusSetIndex = try c.decode(Int.self, forKey: .focusSetIndex)
            kind = try c.decode(WorkoutKind.self, forKey: .kind)
            durationGoalMinutes = try c.decodeIfPresent(Int.self, forKey: .durationGoalMinutes)
            roundsGoal = try c.decodeIfPresent(Int.self, forKey: .roundsGoal)
            location = try c.decode(String.self, forKey: .location)
            rating = try c.decode(Int.self, forKey: .rating)
            activeUserId = try c.decode(String.self, forKey: .activeUserId)
            capturedTracks = try c.decodeIfPresent([WorkoutTrack].self, forKey: .capturedTracks) ?? []
            manualTracks = try c.decodeIfPresent([WorkoutTrack].self, forKey: .manualTracks) ?? []
            removedTrackIDs = try c.decodeIfPresent([UUID].self, forKey: .removedTrackIDs) ?? []
            featuredTrackId = try c.decodeIfPresent(UUID.self, forKey: .featuredTrackId)
            shareFullSoundtrack = try c.decodeIfPresent(Bool.self, forKey: .shareFullSoundtrack) ?? true
            detailedRatings = try c.decodeIfPresent(WorkoutRatings.self, forKey: .detailedRatings) ?? .empty
            restEndDate = try c.decodeIfPresent(Date.self, forKey: .restEndDate)
            restDuration = try c.decodeIfPresent(Double.self, forKey: .restDuration) ?? 0
        }
    }

    /// Serialize the current state. No-op when `isActive == false` so a fresh
    /// app launch with no workout doesn't churn UserDefaults.
    func saveActiveSession(force: Bool = false) {
        guard isActive else { return }
        if !force {
            let elapsed = Date().timeIntervalSince(lastPersistAt)
            guard elapsed >= Self.persistMinInterval else { return }
        }
        lastPersistAt = Date()

        // Snapshot captured tracks from every source so they survive a force-quit
        // (#411 follow-up). The per-source services reset their in-memory caches
        // on `startCapture()`, which fires again on `restoreActiveSession`, so
        // anything captured pre-quit would be lost without this snapshot.
        let appleSnapshot = NowPlayingService.shared.capturedTracksSnapshot()
        let spotifySnapshot = SpotifyNowPlayingService.shared.capturedTracksSnapshot()
        // Merge per-source snapshots with anything we restored from the prior
        // saved blob so back-to-back saves don't drop pre-quit captures. Dedupe
        // by id.
        let allCaptured = appleSnapshot + spotifySnapshot + persistedCapturedTracks
        var seenCaptureIds = Set<UUID>()
        let mergedCaptured = allCaptured.filter { seenCaptureIds.insert($0.id).inserted }

        let snapshot = PersistedSession(
            schemaVersion: Self.savedSessionSchemaVersion,
            workoutId: workoutId,
            workoutName: workoutName,
            exercises: exercises,
            startTime: startTime,
            savedAt: Date(),
            totalPausedDuration: totalPausedDuration,
            defaultRestDuration: defaultRestDuration,
            focusExerciseIndex: focusExerciseIndex,
            focusSetIndex: focusSetIndex,
            kind: kind,
            durationGoalMinutes: durationGoalMinutes,
            roundsGoal: roundsGoal,
            location: location,
            rating: rating,
            activeUserId: activeUserId,
            capturedTracks: mergedCaptured,
            manualTracks: manualTracks,
            removedTrackIDs: Array(removedTrackIDs),
            featuredTrackId: featuredTrackId,
            shareFullSoundtrack: shareFullSoundtrack,
            detailedRatings: detailedRatings,
            // Pause isn't persisted, so neither is a paused rest: its end date
            // is stale until resume moves it.
            restEndDate: isPaused ? nil : restEndDate,
            restDuration: restDuration
        )

        do {
            let data = try JSONEncoder().encode(snapshot)
            UserDefaults.standard.set(data, forKey: Self.savedSessionKey)
        } catch {
            print("[WorkoutLogger] saveActiveSession failed: \(error)")
        }
    }

    /// Read-only check for the saved session id. Used by `XomfitApp` to decide
    /// whether to surface the resume alert before instantiating the runner.
    nonisolated static func peekSavedWorkoutId() -> String? {
        guard let data = UserDefaults.standard.data(forKey: savedSessionKey),
              let snapshot = try? JSONDecoder().decode(PersistedSession.self, from: data) else {
            return nil
        }
        return snapshot.workoutId
    }

    /// Inspect the saved session without restoring it. Returns nil when there
    /// is nothing persisted, or when the blob is unreadable (schema drift).
    nonisolated static func peekSavedSession() -> PersistedSession? {
        guard let data = UserDefaults.standard.data(forKey: savedSessionKey) else { return nil }
        return try? JSONDecoder().decode(PersistedSession.self, from: data)
    }

    /// Clear the saved session blob. Safe to call when none is present.
    nonisolated static func clearSavedSession() {
        UserDefaults.standard.removeObject(forKey: savedSessionKey)
    }

    /// Stale threshold for an auto-cleared restore. Anything older than this
    /// almost certainly belongs to a session the user abandoned days ago.
    static let staleSessionAge: TimeInterval = 60 * 60 * 12  // 12h

    /// Hands the keep-alive the session iOS kept running through a crash (#528),
    /// with the start of the only workout that could still take it over: a saved
    /// one `restoreActiveSession` would accept.
    func recoverKeepAlive() {
        var resumable: Date?
        if !isActive, let snapshot = Self.peekSavedSession(),
           snapshot.schemaVersion == Self.savedSessionSchemaVersion,
           Date().timeIntervalSince(snapshot.savedAt) <= Self.staleSessionAge {
            resumable = snapshot.startTime
        }
        keepAlive.recover(resumableWorkoutStartedAt: resumable)
    }

    /// Restore an in-flight workout snapshot. Drops it (and ends any lingering
    /// Live Activity / scheduled notifications) when older than `staleSessionAge`.
    /// Returns `true` when the workout was successfully restored.
    @discardableResult
    func restoreActiveSession() -> Bool {
        guard let snapshot = Self.peekSavedSession() else { return false }
        guard snapshot.schemaVersion == Self.savedSessionSchemaVersion else {
            // Schema mismatch — drop the orphan blob + kill any LA so the user
            // doesn't keep seeing stale Dynamic Island data.
            Self.clearSavedSession()
            Self.endAllOrphanLiveActivities()
            return false
        }

        let age = Date().timeIntervalSince(snapshot.savedAt)
        if age > Self.staleSessionAge {
            // Stale — wipe persisted blob, end any lingering Live Activity,
            // and cancel any scheduled rest notification for that workoutId.
            NotificationService.shared.cancelRestTimerNotification(workoutId: snapshot.workoutId)
            Self.clearSavedSession()
            Self.endAllOrphanLiveActivities()
            return false
        }

        // Rehydrate.
        workoutId = snapshot.workoutId
        workoutName = snapshot.workoutName
        exercises = snapshot.exercises
        startTime = snapshot.startTime
        totalPausedDuration = snapshot.totalPausedDuration
        defaultRestDuration = snapshot.defaultRestDuration
        focusExerciseIndex = snapshot.focusExerciseIndex
        focusSetIndex = snapshot.focusSetIndex
        kind = snapshot.kind
        durationGoalMinutes = snapshot.durationGoalMinutes
        roundsGoal = snapshot.roundsGoal
        location = snapshot.location
        rating = snapshot.rating
        activeUserId = snapshot.activeUserId
        cachedHistory = nil

        // Pause doesn't survive a cold launch. The rest timer does: iOS kills
        // backgrounded apps mid-rest all the time, and the rest notification
        // is still pending from before the kill, so only the countdown needs
        // rebuilding.
        isPaused = false
        pausedAt = nil
        isRestTimerMinimized = false
        restEndDate = snapshot.restEndDate
        restDuration = snapshot.restDuration
        isRestTimerActive = snapshot.restEndDate != nil
        restTimeRemaining = 0
        tickRestTimer()
        // Already alarmed via the notification while the app was dead.
        lastRestHapticSecond = isRestTimerActive && restTimeRemaining <= 0 ? 0 : nil
        showExerciseTransition = false
        activeCelebration = nil

        // Restore soundtrack state (#411 follow-up). Captured tracks from
        // BEFORE the quit are pushed onto `persistedCapturedTracks` so
        // `curatedTracksSnapshot` continues to see them after the per-source
        // services reset on the fresh `startCapture()` below. Manual / removed
        // / featured / share-all all round-trip directly.
        persistedCapturedTracks = snapshot.capturedTracks
        manualTracks = snapshot.manualTracks
        removedTrackIDs = Set(snapshot.removedTrackIDs)
        featuredTrackId = snapshot.featuredTrackId
        shareFullSoundtrack = snapshot.shareFullSoundtrack
        detailedRatings = snapshot.detailedRatings

        isActive = true
        isPresented = true
        // Without this a restored workout never ticks: the rest countdown and
        // the watch pushes stay frozen until a new workout starts.
        startSessionTicker()
        // Start a fresh Live Activity for the resumed session — the previous
        // one (if any) is killed below so we don't stack two.
        Self.endAllOrphanLiveActivities()
        startLiveActivity()

        // Re-arm soundtrack capture so the user's existing music session resumes
        // being recorded for the rest of the workout.
        NowPlayingService.shared.startCapture()
        SpotifyNowPlayingService.shared.startCapture()

        return true
    }

    /// Convenience: explicitly decline a restore. Same effect as `discardWorkout`
    /// for cleanup purposes, but doesn't touch in-memory state (because there
    /// isn't any yet) — just kills the persisted blob + any orphan LA.
    nonisolated static func declineRestore() {
        // Cancel any rest notification keyed to the persisted workout id.
        let savedId = peekSavedWorkoutId()
        clearSavedSession()
        Task { @MainActor in
            if let savedId {
                NotificationService.shared.cancelRestTimerNotification(workoutId: savedId)
            }
            endAllOrphanLiveActivities()
            PhoneWorkoutSession.shared.dropRecovered()
        }
    }

    /// End every Xomfit Live Activity currently tracked by ActivityKit, with
    /// immediate dismissal. Use this when discarding / declining / detecting a
    /// stale session — `liveActivity` may be nil on cold launch even though
    /// the OS still shows the bar.
    @MainActor
    static func endAllOrphanLiveActivities() {
        for activity in Activity<XomfitWidgetAttributes>.activities {
            let finalState = XomfitWidgetAttributes.ContentState(
                elapsedSeconds: 0,
                completedSets: 0,
                totalSets: 0,
                currentExercise: "Ended",
                totalExercises: 0
            )
            Task {
                await activity.end(
                    .init(state: finalState, staleDate: nil),
                    dismissalPolicy: .immediate
                )
            }
        }
    }

    // MARK: - Finish Workout

    /// Assembles the post-workout summary.
    ///
    /// Badges are diffed against history *without* this workout, so the summary
    /// reports what this session earned rather than everything the lifter holds.
    ///
    /// `firstPRDate` and `rankedTiers` are deliberately passed identically to
    /// both sides of the diff, which means the "First PR" and strength-tier
    /// badges can never appear here. That is intentional, not an oversight:
    /// both already have their own section in the summary, and listing a tier
    /// promotion twice reads as a bug.
    private func buildSummary(
        for workout: Workout,
        historyBefore: [Workout]
    ) -> WorkoutSummary {
        let before = Set(
            BadgeEvaluator.unlocked(for: historyBefore, firstPRDate: nil).map(\.id)
        )
        let after = BadgeEvaluator.unlocked(for: historyBefore + [workout], firstPRDate: nil)
        let newBadges = after.filter { !before.contains($0.id) }

        let beatTheClock = workout.exercises.reduce(0) { total, exercise in
            total + exercise.sets.filter { $0.beatRestTimer }.count
        }

        return WorkoutSummary(
            workoutName: workout.name,
            // `duration` already nets out paused intervals; end-minus-start
            // would count time the lifter explicitly stopped the clock for.
            duration: duration,
            totalVolume: workout.totalVolume,
            totalSets: workout.totalSets,
            exerciseCount: workout.exercises.count,
            beatTheClockSets: beatTheClock,
            personalRecords: sessionPRs,
            tierUps: sessionTierUps,
            newBadges: newBadges
        )
    }

    func finishWorkout(userId: String, notes: String? = nil, photoURLs: [String]? = nil) async {
        endLiveActivity()
        isSaving = true
        errorMessage = nil

        // For sets/reps workouts: keep only completed sets per exercise.
        // For timed-circuit workouts: synthesize one "completed" set per round the
        // user checked off, so the saved Workout reflects what they actually did.
        let completedExercises: [WorkoutExercise]
        if kind == .timedCircuit {
            completedExercises = exercises.enumerated().compactMap { idx, ex in
                let rounds = circuitCompletedRounds[idx] ?? []
                guard !rounds.isEmpty else { return nil }
                let now = Date()
                let circuitSets: [WorkoutSet] = rounds.sorted().map { _ in
                    WorkoutSet(
                        id: UUID().uuidString,
                        exerciseId: ex.exercise.id,
                        weight: 0,
                        reps: 0,
                        rpe: nil,
                        isPersonalRecord: false,
                        completedAt: now
                    )
                }
                var copy = WorkoutExercise(
                    id: ex.id,
                    exercise: ex.exercise,
                    sets: circuitSets,
                    notes: ex.notes,
                    selectedGrip: ex.selectedGrip,
                    selectedAttachment: ex.selectedAttachment,
                    selectedPosition: ex.selectedPosition,
                    selectedLaterality: ex.selectedLaterality
                )
                copy.supersetGroupId = ex.supersetGroupId
                copy.restSeconds = ex.restSeconds
                return copy
            }
        } else {
            completedExercises = exercises.compactMap { ex in
                let doneSets = ex.sets.filter { $0.completedAt != Date.distantPast }
                guard !doneSets.isEmpty else { return nil }
                var copy = WorkoutExercise(
                    id: ex.id,
                    exercise: ex.exercise,
                    sets: doneSets,
                    notes: ex.notes,
                    selectedGrip: ex.selectedGrip,
                    selectedAttachment: ex.selectedAttachment,
                    selectedPosition: ex.selectedPosition,
                    selectedLaterality: ex.selectedLaterality
                )
                copy.supersetGroupId = ex.supersetGroupId
                copy.restSeconds = ex.restSeconds
                return copy
            }
        }

        let trimmedNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedLocation = location.trimmingCharacters(in: .whitespacesAndNewlines)

        // Pull the Now Playing capture and attach it to the saved workout.
        // Empty list when the user denied Apple Music access or only used non-Apple Music sources.
        let appleMusicTracks = NowPlayingService.shared.stopCapture()
        let spotifyTracks = SpotifyNowPlayingService.shared.stopCapture()
        // Merge with `persistedCapturedTracks` so songs captured BEFORE a
        // force-quit + restore still attach to the saved workout (#411 follow-up).
        let allCaptured = appleMusicTracks + spotifyTracks + manualTracks + persistedCapturedTracks
        var seenFinishIds = Set<UUID>()
        let capturedTracks = allCaptured
            .filter { track in
                guard !removedTrackIDs.contains(track.id) else { return false }
                return seenFinishIds.insert(track.id).inserted
            }
            .sorted { $0.capturedAt < $1.capturedAt }

        // Featured soundtrack pick (#410). Only carry through when the chosen
        // track survived the curated soundtrack (i.e. wasn't removed before
        // finish), otherwise drop it so we don't ship a dangling id.
        let validFeaturedId: String? = {
            guard let picked = featuredTrackId,
                  capturedTracks.contains(where: { $0.id == picked }) else { return nil }
            return picked.uuidString
        }()

        // Snapshot the badge state BEFORE this workout joins the cache, so the
        // summary can report what this session actually pushed over the line.
        let historyBefore = WorkoutService.shared.fetchWorkoutsFromCache(userId: userId)

        let workout = Workout(
            id: UUID().uuidString,
            userId: userId,
            name: workoutName,
            exercises: completedExercises,
            startTime: startTime,
            endTime: Date(),
            notes: trimmedNotes?.isEmpty == false ? trimmedNotes : nil,
            location: trimmedLocation.isEmpty ? nil : trimmedLocation,
            rating: rating > 0 ? rating : nil,
            tracks: capturedTracks,
            kind: kind,
            durationGoalMinutes: durationGoalMinutes,
            roundsGoal: roundsGoal,
            featuredTrackId: validFeaturedId,
            shareFullSoundtrack: shareFullSoundtrack,
            detailedRatings: detailedRatings.hasAnyRating ? detailedRatings : nil
        )

        lastSummary = buildSummary(for: workout, historyBefore: historyBefore)

        // Save workout to Supabase (queues for retry on failure).
        let persisted = await WorkoutService.shared.saveWorkout(workout)
        print("[WorkoutLogger] finishWorkout — saveWorkout persisted=\(persisted) workoutId=\(workout.id)")

        // Always attempt to post to feed regardless of whether the workout
        // save was immediate or queued. Feed post is independent: if the
        // save was queued the post may also fail (offline), but both paths
        // are retried (SyncManager for the workout; the do/catch below
        // surfaces the feed error so the user knows to refresh). (#386)
        do {
            try await FeedService.shared.postWorkoutToFeed(workout: workout, userId: userId, caption: workout.notes, photoURLs: photoURLs)
            print("[WorkoutLogger] finishWorkout — feed post succeeded")
        } catch {
            print("[WorkoutLogger] finishWorkout — feed post FAILED, queuing retry: \(error)")
            // Non-fatal: workout is saved (or queued). Queue the feed post
            // for retry so a transient/offline failure at finish time still
            // lands the card — previously this was swallowed and the post
            // was lost forever, so the workout never appeared. (#386)
            if let payload = try? JSONEncoder().encode(workout),
               let payloadString = String(data: payload, encoding: .utf8) {
                SyncManager.shared.enqueue(
                    SyncOperation(
                        type: .postFeedItem,
                        entityId: workout.id,
                        userId: userId,
                        payload: payloadString
                    )
                )
            }
        }

        // Update widget data
        let allWorkouts = await WorkoutService.shared.fetchWorkouts(userId: userId)
        let weekStart = Calendar.current.date(from: Calendar.current.dateComponents([.yearForWeekOfYear, .weekOfYear], from: Date())) ?? Date()
        let weekWorkouts = allWorkouts.filter { $0.startTime >= weekStart }
        let weeklyVolume = weekWorkouts.reduce(0.0) { $0 + $1.totalVolume }
        let streak = WorkoutInsights.currentStreak(workouts: allWorkouts)
        let latestPR = allWorkouts.flatMap { $0.exercises.flatMap { $0.sets } }
            .filter { $0.isPersonalRecord }
            .max(by: { $0.completedAt < $1.completedAt })
        let prText: String? = if let pr = latestPR,
            let ex = allWorkouts.flatMap({ $0.exercises }).first(where: { $0.sets.contains(where: { $0.id == pr.id }) }) {
            "\(ex.exercise.name) \(Int(pr.weight)) lbs"
        } else {
            nil
        }
        WidgetDataService.shared.updateAfterWorkout(
            streak: streak,
            weeklyVolume: weeklyVolume,
            weeklyWorkouts: weekWorkouts.count,
            lastWorkoutName: workout.name,
            lastWorkoutDate: workout.startTime,
            recentPR: prText
        )

        // Only discard local state after successful save
        isSaving = false
        endSession()
    }

}

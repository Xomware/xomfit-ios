# Weight recommendations + Arsenal catalog expansion

**Status:** Draft

## Problem

Weight recs are off for four reasons, each traced to a file:

1. **History ignores the machine.** `ExerciseHistory` keys "last time" on
   `ExerciseVariant.key` (exercise + grip + attachment + position + laterality).
   `selectedMachineId` is local-only — never written to `workout_exercises`
   (`Services/WorkoutService.swift:553`) — so it can't be in the key. Four
   Arsenal machines map to `ex-machine-press` and share one history; plate-loaded
   leverage differs a lot between them.
2. **No session-to-session progression.** Prefill replays last session's
   numbers (`ExerciseHistory.prefill`). `ProgressiveOverloadEngine` was built
   for this but nothing calls it.
3. **In-session logic works against what the lifter does.**
   `prefillNextSetWithProgression` (`WorkoutLoggerViewModel.swift:1010`) only
   fills 0/0 sets, so it rarely fires. When it does, it adds +1 rep per set
   (fatigue goes the other way) and a flat +5 lb whatever the equipment. When
   the lifter goes heavier or lighter than the prefill, the remaining sets keep
   the stale numbers.
4. **AI Coach guesses blind.** The prompt context
   (`AICoachViewModel.buildWorkoutContext`) shows only the top 2 exercises
   per workout and the top 5 PRs. For any other lift, `targetWeight` is invented.
   The "Last" hint (`lastSetHint`) falls back to last session's *heaviest* set,
   not the set in the same position, so on a pyramid it points at the top set.

## Approach

One pure recommender, used by prefill, the hint and AI Coach.

**`WeightRecommender`** (new, `Models/`, pure, unit tested):
- Input: the variant's last few sessions of working sets (most recent first)
  and the target reps when a template or AI Coach supplies one.
- Load step: inferred from the lifter's own history (smallest gap between
  distinct weights logged for that variant, clamped 2.5–20). Falls back to
  equipment defaults (barbell 5, dumbbell 5, plate-loaded 10, cable and
  selectorized 10). A selectorized stack learns its real step.
- Progression on the top working set:
  - All working sets hit their reps, and RPE ≤ 8 or not logged → +1 step.
  - First set missed its reps by ≥ 2 in each of the last 2 sessions → −1 step.
  - Otherwise, same weight.
- Output: last session's set-by-set pattern shifted by that delta, so a
  pyramid stays a pyramid.
- With no target reps and no history, it returns nothing. No guessing from
  bodyweight.

**In-session:** after a set is completed, every later pending, non-drop set
still holding its untouched prefill shifts by (completed weight − its prefill
weight). Reps stay as they are. This replaces the +1 rep / +5 lb rule.

**Machine-aware history:** add a nullable `selected_machine_id` column to
`workout_exercises`, then write and read it. `ExerciseHistory` prefers sessions
on the same machine and falls back to the variant. `ExerciseVariant.key` and PR
`variant_key` stay unchanged, so no PRs are orphaned. History logged before the
column existed has no machine and falls back to the variant.

**AI Coach:** when `build_workout` returns, the app overwrites each
`targetWeight` with the recommender's output whenever there's history for that
exercise. The model's number is used only for lifts with no history.

## Decomposition (one PR each, batched on `release/<next>`)

| # | PR | Size | Deps |
|---|---|---|---|
| 1a | New exercises + strength standards for the new machines | ~150 data | none |
| 1b | Arsenal catalog: 34 machines (Reloaded, M-1, FORGEX, Alpha) | ~250 data | 1a |
| 2 | Migration + write/read `selected_machine_id` | ~40 | none |
| 3 | `ExerciseHistory` prefers same-machine sessions + tests | ~50 | 2 |
| 4 | `WeightRecommender` + tests; delete `ProgressiveOverloadEngine` + its tests | ~120 | none |
| 5 | Prefill and "Last" hint use the recommender | ~50 | 3, 4 |
| 6 | In-session deviation shift replaces `prefillNextSetWithProgression` + tests | ~50 | 5 |
| 7 | AI Coach `targetWeight` overwritten from the recommender | ~30 | 4 |

PR 4 lands the new code unused, and PR 5 switches the callers over, so a revert
is one PR.

## Machines

Source: Arsenal's main-site catalog feed and its Shopify shop. Full table:
`/private/tmp/claude-501/s/286805354915/scratchpad/arsenal-lineup.md` (copy it
into this folder as `ARSENAL.md` when PR 1 starts). All 34 machines already in
the catalog are still current.

**To add (34 rows):**
- **Reloaded (5):** Posterior Chain Developer, Hip Hack Press, Horizontal Leg
  Press, Linear Smith Shoulder Press, Multi Grip Pulldown/High Row.
- **M-1 (6):** Bicep Curl, Glute Isolator, Lat Pulldown, Inner/Outer Thigh,
  Overhead Tricep Extension, Basic Trainer (seated row and pulldown stations).
- **FORGEX (12, a new plate-loaded series):** Converging Chest Press, Wide Chest
  Press, Upright Decline Fly, Diverging Row, Seated Row, Scorpion High Row,
  Shoulder Press, Seated ISO Bicep Curl, Seated Tricep Extension, Leg
  Extension, Lying Leg Curl, Pivot Leg Press. None of the pages says
  "plate-loaded"; that's inferred from weight storage and the lack of a stack.
- **Alpha stations (7):** Standing Preacher Curl, Glute/Ham Developer, 45°
  Back Extension, Vertical Knee Raise/Dip, Sissy Squat Stand, Push Pull Sled,
  DB/Row Kickback Bench.
- **Alpha rack attachments (4):** Jammer Arms, Landmine, Split Squat, Dip.

**New `ExerciseDatabase` entries needed (~10).** These have no existing id:
machine bicep curl, machine tricep extension, hip adduction machine, hip
abduction machine, 45° back extension, captain's-chair knee raise, sled push,
jammer press, landmine row, machine decline fly. Each one also needs a
`StrengthStandards` profile (or an explicit "not ranked" entry) and an icon
mapping.

PR 1 splits in two:
- **1a.** New exercises + standards (~150 lines of data).
- **1b.** Catalog entries (~250 lines of data).

Some machine names differ between Arsenal's main site and its shop. The
catalog uses the shop names, the same as the existing entries.

## Risks / open questions

- Migration ordering: `wt-546` and `wt-543` also touch `supabase/migrations`.
  Use a date-prefixed filename after theirs.
- Progression thresholds (RPE ≤ 8, miss by ≥ 2) are judgment calls. Tests pin
  them, so tuning later is a one-line change.
- Workouts fetched before PR 2 ships have no machine id. Same-machine history
  only becomes accurate from that point on.

## Verification

- Unit tests (RED first) for `WeightRecommender`, same-machine history
  fallback, and the in-session shift.
- Release archive at iOS 18.0 (CLAUDE.md command).
- Runtime: run the auth-bypass harness, start a workout from fixtures, complete
  a set heavier than the prefill, and screenshot the remaining sets shifted.

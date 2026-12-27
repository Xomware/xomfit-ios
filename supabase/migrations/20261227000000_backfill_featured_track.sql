-- Stars made before the app saved workouts.featured_track_id (#546) survive only in
-- the workout's feed post, as a title. Copy each back onto its workout by matching
-- that title among the workout's tracks; the earliest capture wins a repeated title.
-- The id is uppercased because the app matches it against UUID.uuidString.
with stars as (
  select lower(x.p->>'workoutId') as workout_id, x.p->>'featuredTrackTitle' as title
  from public.feed_items f,
       lateral (
         select case jsonb_typeof(f.payload)
           when 'string' then (f.payload #>> '{}')::jsonb
           else f.payload
         end
       ) as x(p)
  where f.activity_type = 'workout' and x.p ? 'featuredTrackTitle'
),
picks as (
  select distinct on (lower(t.workout_id::text)) lower(t.workout_id::text) as workout_id, t.id
  from stars s
  join public.workout_tracks t on lower(t.workout_id::text) = s.workout_id and t.title = s.title
  order by lower(t.workout_id::text), t.captured_at
)
update public.workouts w
set featured_track_id = upper(p.id::text)
from picks p
where lower(w.id::text) = p.workout_id
  and w.featured_track_id is null;

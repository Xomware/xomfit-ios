-- WorkoutService.setFeaturedTrack / setShareFullSoundtrack have written these
-- since #410, but the columns were never created, so every write failed and
-- was swallowed (#546).
alter table public.workouts
  add column if not exists featured_track_id text,
  add column if not exists share_full_soundtrack boolean not null default true;

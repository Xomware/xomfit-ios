-- Prime SmartStrength curve setting (1-5) a set was done at. Null off curve machines.
alter table public.workout_sets
  add column if not exists curve_setting smallint
  check (curve_setting between 1 and 5);

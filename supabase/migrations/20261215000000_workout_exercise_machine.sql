-- MachineCatalog id of the machine an exercise was performed on. Weight history
-- prefers sessions on the same machine, since plate-loaded leverage differs
-- between machines that share an exercise (#554).
alter table public.workout_exercises
  add column if not exists selected_machine_id text;

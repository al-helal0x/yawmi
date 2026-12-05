-- GENERATED from build/spec.py (phase 3b). DO NOT EDIT. Owner: Manager.
-- Additive only. Soft link (no foreign key): see contracts/phase3_routines.md section 3b.

alter table routines add column if not exists anchor_routine_id uuid;
alter table routines add column if not exists anchor_side text;

alter table routines drop constraint if exists routines_p3b_check;
alter table routines add constraint routines_p3b_check check (
  (anchor_side is null or anchor_side in ('before', 'after'))
  and ((anchor_routine_id is null) = (anchor_side is null))
  and anchor_routine_id is distinct from id);

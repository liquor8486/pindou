-- Repair deployments where the rectangular-pattern migration was not
-- applied (or PostgREST still sees the legacy schema). Safe to run repeatedly.
begin;

alter table public.patterns
  add column if not exists width integer,
  add column if not exists height integer;

-- Remove the old square-only guard before accepting adaptive rectangular sizes.
alter table public.patterns
  drop constraint if exists patterns_grid_size_check,
  drop constraint if exists patterns_grid_size_check1,
  drop constraint if exists patterns_check;

-- New rectangular records retain the legacy scalar column for old clients.
alter table public.patterns
  alter column grid_size drop not null,
  alter column grid_size drop default;

update public.patterns
set width = coalesce(width, grid_size),
    height = coalesce(height, grid_size)
where width is null or height is null;

alter table public.patterns
  alter column width set not null,
  alter column height set not null;

do $$
begin
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.patterns'::regclass
      and conname = 'patterns_width_range'
  ) then
    alter table public.patterns
      add constraint patterns_width_range check (width between 1 and 84);
  end if;
  if not exists (
    select 1 from pg_constraint
    where conrelid = 'public.patterns'::regclass
      and conname = 'patterns_height_range'
  ) then
    alter table public.patterns
      add constraint patterns_height_range check (height between 1 and 84);
  end if;
end $$;

notify pgrst, 'reload schema';
commit;

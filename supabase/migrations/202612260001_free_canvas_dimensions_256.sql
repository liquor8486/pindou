-- v0.4.4: permit rectangular and free-canvas pattern dimensions up to 256.
-- Safe to re-run. Existing square rows are backfilled from grid_size; newer
-- clients continue sending grid_size for compatibility with older clients.
begin;

alter table public.patterns
  add column if not exists width integer,
  add column if not exists height integer;

alter table public.patterns
  drop constraint if exists patterns_grid_size_check,
  drop constraint if exists patterns_grid_size_check1,
  drop constraint if exists patterns_check,
  drop constraint if exists patterns_grid_size_range,
  drop constraint if exists patterns_width_range,
  drop constraint if exists patterns_height_range;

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

alter table public.patterns
  add constraint patterns_width_range check (width between 1 and 256),
  add constraint patterns_height_range check (height between 1 and 256),
  add constraint patterns_grid_size_range
    check (grid_size is null or grid_size between 1 and 256);

comment on column public.patterns.grid_size is
  'Legacy compatibility dimension; width and height are authoritative for rectangles.';

notify pgrst, 'reload schema';
commit;

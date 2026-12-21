-- v0.3.0: keep legacy grid_size readable while storing rectangular geometry.
-- The client only syncs cell codes and metadata; source images never leave device.
alter table public.patterns
  add column if not exists width integer,
  add column if not exists height integer;

-- Older installations may have a generated/renamed constraint identifier.
alter table public.patterns
  drop constraint if exists patterns_grid_size_check,
  drop constraint if exists patterns_grid_size_check1,
  drop constraint if exists patterns_check;

update public.patterns
set width = coalesce(width, grid_size),
    height = coalesce(height, grid_size)
where width is null or height is null;

alter table public.patterns
  alter column width set not null,
  alter column height set not null;

alter table public.patterns
  add constraint patterns_width_range check (width between 1 and 84),
  add constraint patterns_height_range check (height between 1 and 84);

comment on column public.patterns.grid_size is
  'Legacy compatibility field; new clients use width and height. For new records this mirrors width.';
comment on column public.patterns.width is 'Pattern grid column count.';
comment on column public.patterns.height is 'Pattern grid row count.';

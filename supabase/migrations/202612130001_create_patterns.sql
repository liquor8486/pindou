-- PinDou uses the public client key only. Never put a server key in the app.
create extension if not exists pgcrypto;

create table if not exists public.patterns (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  name text not null check (char_length(name) between 1 and 160),
  grid_size integer not null check (grid_size in (29, 52, 104)),
  cells jsonb not null,
  color_counts jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create index if not exists patterns_user_updated_idx
  on public.patterns (user_id, updated_at desc);

alter table public.patterns enable row level security;

revoke all on public.patterns from anon;
grant select, insert, update, delete on public.patterns to authenticated;

drop policy if exists "patterns_select_own" on public.patterns;
create policy "patterns_select_own"
  on public.patterns for select
  using (user_id = auth.uid());

drop policy if exists "patterns_insert_own" on public.patterns;
create policy "patterns_insert_own"
  on public.patterns for insert
  with check (user_id = auth.uid());

drop policy if exists "patterns_update_own" on public.patterns;
create policy "patterns_update_own"
  on public.patterns for update
  using (user_id = auth.uid())
  with check (user_id = auth.uid());

drop policy if exists "patterns_delete_own" on public.patterns;
create policy "patterns_delete_own"
  on public.patterns for delete
  using (user_id = auth.uid());

-- Protect the LWW decision against a device that fetched just before another
-- device wrote a newer version. A stale upsert becomes a no-op; the next pull
-- replaces that device's local copy with this newer row.
create or replace function public.keep_newer_pindou_pattern()
returns trigger
language plpgsql
set search_path = public
as $$
begin
  if new.updated_at < old.updated_at then
    return old;
  end if;
  return new;
end;
$$;

drop trigger if exists patterns_lww_guard on public.patterns;
create trigger patterns_lww_guard
  before update on public.patterns
  for each row execute function public.keep_newer_pindou_pattern();

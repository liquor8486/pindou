-- Opt-in public snapshots. No policy changes on private public.patterns.
begin;
create table public.community_patterns (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null check (length(btrim(name)) between 1 and 160),
  width integer not null check (width between 1 and 104),
  height integer not null check (height between 1 and 104),
  cells jsonb not null check (jsonb_typeof(cells) = 'array'
    and jsonb_array_length(cells) = width * height and octet_length(cells::text) <= 100000),
  created_at timestamptz not null default now()
);
create index community_patterns_latest on public.community_patterns(created_at desc,id);
alter table public.community_patterns enable row level security;
revoke all on public.community_patterns from public, anon, authenticated;
grant select on public.community_patterns to anon, authenticated;
grant insert (name,width,height,cells), delete on public.community_patterns to authenticated;
create policy community_read on public.community_patterns for select using (true);
create policy community_publish on public.community_patterns for insert to authenticated
  with check(user_id = (select auth.uid()));
create policy community_withdraw on public.community_patterns for delete to authenticated
  using(user_id = (select auth.uid()));
notify pgrst, 'reload schema';
commit;

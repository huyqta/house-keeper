-- Households and their members. A user belongs to at most one household (MVP).

create table public.households (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(name) between 1 and 80),
  storage_provider public.storage_provider,          -- chosen by the owner at onboarding
  storage_config jsonb,                              -- encrypted server-side; never readable by clients
  currency char(3) not null default 'VND',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);

create table public.members (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  display_name text not null check (char_length(display_name) between 1 and 60),
  role public.member_role not null default 'member',
  avatar_asset_id uuid,                               -- FK added with assets
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (household_id, user_id),
  unique (id, household_id)
);
-- One active household per account (multi-household is out of MVP scope).
create unique index members_one_household_per_user
  on public.members (user_id) where deleted_at is null;
create index members_household_idx on public.members (household_id);

select private.track_updates('public.households');
select private.track_updates('public.members');

-- Households the current user belongs to. SECURITY DEFINER avoids RLS
-- recursion on members; evaluated once per statement inside `in (...)`.
create function private.my_household_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.household_id
  from public.members m
  where m.user_id = auth.uid() and m.deleted_at is null
$$;

create function private.my_owned_household_ids()
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.household_id
  from public.members m
  where m.user_id = auth.uid() and m.role = 'owner' and m.deleted_at is null
$$;

revoke all on function private.my_household_ids() from public;
revoke all on function private.my_owned_household_ids() from public;
grant execute on function private.my_household_ids() to authenticated;
grant execute on function private.my_owned_household_ids() to authenticated;

alter table public.households enable row level security;
alter table public.members enable row level security;

-- Column privileges: storage_config is server-only (AI_GUIDE rule 1), and
-- storage_provider is changed only through /storage-connect|migrate.
revoke all on public.households from anon, authenticated;
grant select (id, name, storage_provider, currency, created_at, updated_at, deleted_at)
  on public.households to authenticated;
grant update (name) on public.households to authenticated;

create policy households_select on public.households
  for select to authenticated
  using (id in (select private.my_household_ids()));

create policy households_update_owner on public.households
  for update to authenticated
  using (id in (select private.my_owned_household_ids()))
  with check (id in (select private.my_owned_household_ids()));

-- Households are created through an RPC (task #4) so the creator becomes owner atomically.

revoke all on public.members from anon;
create policy members_select on public.members
  for select to authenticated
  using (household_id in (select private.my_household_ids()));

-- Only the owner invites/removes members or changes roles.
create policy members_insert_owner on public.members
  for insert to authenticated
  with check (household_id in (select private.my_owned_household_ids()));

create policy members_update_owner on public.members
  for update to authenticated
  using (household_id in (select private.my_owned_household_ids()))
  with check (household_id in (select private.my_owned_household_ids()));

create policy members_delete_owner on public.members
  for delete to authenticated
  using (household_id in (select private.my_owned_household_ids()));

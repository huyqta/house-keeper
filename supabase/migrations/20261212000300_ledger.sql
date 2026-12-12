-- Files (assets), entries, transactions, line items, categories.
-- Child tables carry household_id plus a composite FK to their parent so a
-- row can never point at another household's data.

create table public.assets (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  sha256 char(64) not null check (sha256 ~ '^[0-9a-f]{64}$'),
  phash bigint,                                       -- 64-bit perceptual hash
  mime text not null,
  bytes bigint not null check (bytes > 0),
  width int check (width > 0),
  height int check (height > 0),
  provider public.storage_provider not null,
  provider_ref text,                                  -- Drive fileId or R2 key
  status public.asset_status not null default 'pending',
  uploaded_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  -- AI_GUIDE rule 3: one store, each file once.
  unique (household_id, sha256),
  unique (id, household_id)
);
create index assets_household_updated_idx on public.assets (household_id, updated_at);

alter table public.members
  add constraint members_avatar_fk
  foreign key (avatar_asset_id, household_id) references public.assets (id, household_id);

create table public.categories (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 60),
  type public.category_type not null default 'expense',
  parent_id uuid,
  icon text,                                          -- tone key: food, education, transport, income, utilities…
  monthly_budget numeric(14, 0) check (monthly_budget >= 0),
  position int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, household_id),
  foreign key (parent_id, household_id) references public.categories (id, household_id)
);
create unique index categories_name_unique
  on public.categories (household_id, lower(name)) where deleted_at is null;

create table public.entries (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  kind public.entry_kind not null,
  title text,
  body_text text,                                     -- full text read by AI (for embeddings)
  occurred_on date,
  source public.entry_source not null,
  -- AI_GUIDE rule 4: AI output stays pending until the user taps Save.
  status public.entry_status not null default 'pending_review',
  ai_model text,
  ai_confidence real check (ai_confidence between 0 and 1),
  ai_raw jsonb,
  created_by uuid references auth.users (id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, household_id)
);
create index entries_household_updated_idx on public.entries (household_id, updated_at);
create index entries_household_status_idx on public.entries (household_id, status);
create index entries_household_occurred_idx on public.entries (household_id, occurred_on);

create table public.entry_assets (
  entry_id uuid not null,
  asset_id uuid not null,
  household_id uuid not null references public.households (id) on delete cascade,
  position int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  primary key (entry_id, asset_id),
  foreign key (entry_id, household_id) references public.entries (id, household_id) on delete cascade,
  foreign key (asset_id, household_id) references public.assets (id, household_id) on delete cascade
);
create index entry_assets_asset_idx on public.entry_assets (asset_id);

create table public.transactions (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  entry_id uuid not null,
  type public.transaction_type not null,
  -- AI_GUIDE rule 2: integer VND; the sign comes from `type`.
  amount numeric(14, 0) not null check (amount >= 0),
  currency char(3) not null default 'VND',
  category_id uuid,
  member_id uuid,
  merchant text,
  paid_on date,
  payment_method text check (payment_method in ('cash', 'card', 'bank_transfer', 'ewallet', 'unknown')),
  -- AI_GUIDE rule 9: only the last 4 digits of a bank account are stored.
  account_last4 char(4) check (account_last4 ~ '^[0-9]{4}$'),
  note text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, household_id),
  foreign key (entry_id, household_id) references public.entries (id, household_id) on delete cascade,
  foreign key (category_id, household_id) references public.categories (id, household_id),
  foreign key (member_id, household_id) references public.members (id, household_id)
);
create index transactions_household_updated_idx on public.transactions (household_id, updated_at);
create index transactions_household_paid_idx on public.transactions (household_id, paid_on);
create index transactions_entry_idx on public.transactions (entry_id);
create index transactions_category_idx on public.transactions (category_id);

create table public.line_items (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  transaction_id uuid not null,
  name text not null,
  qty numeric(12, 3),                                 -- quantities may be fractional (1,5 kg)
  unit_price numeric(14, 0) check (unit_price >= 0),
  total numeric(14, 0) check (total >= 0),
  position int not null default 0,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  foreign key (transaction_id, household_id)
    references public.transactions (id, household_id) on delete cascade
);
create index line_items_transaction_idx on public.line_items (transaction_id);

select private.track_updates('public.assets');
select private.track_updates('public.categories');
select private.track_updates('public.entries');
select private.track_updates('public.entry_assets');
select private.track_updates('public.transactions');
select private.track_updates('public.line_items');

-- RLS: members read/write their household's rows; hard delete is owner-only
-- (members soft-delete by setting deleted_at).
do $$
declare
  t text;
begin
  foreach t in array array['categories', 'entries', 'entry_assets', 'transactions', 'line_items']
  loop
    execute format('alter table public.%I enable row level security', t);
    execute format('revoke all on public.%I from anon', t);
    execute format(
      'create policy %1$s_select on public.%1$I for select to authenticated
         using (household_id in (select private.my_household_ids()))', t);
    execute format(
      'create policy %1$s_insert on public.%1$I for insert to authenticated
         with check (household_id in (select private.my_household_ids()))', t);
    execute format(
      'create policy %1$s_update on public.%1$I for update to authenticated
         using (household_id in (select private.my_household_ids()))
         with check (household_id in (select private.my_household_ids()))', t);
    execute format(
      'create policy %1$s_delete_owner on public.%1$I for delete to authenticated
         using (household_id in (select private.my_owned_household_ids()))', t);
  end loop;
end;
$$;

-- Assets: members may read and register files; status/provider_ref are set
-- by Edge Functions after verifying the upload (/assets-complete).
alter table public.assets enable row level security;
revoke all on public.assets from anon, authenticated;
grant select on public.assets to authenticated;
grant insert (id, household_id, sha256, phash, mime, bytes, width, height, provider, uploaded_by)
  on public.assets to authenticated;
grant delete on public.assets to authenticated;

create policy assets_select on public.assets
  for select to authenticated
  using (household_id in (select private.my_household_ids()));

create policy assets_insert on public.assets
  for insert to authenticated
  with check (
    household_id in (select private.my_household_ids())
    and uploaded_by = auth.uid()
  );

create policy assets_delete_owner on public.assets
  for delete to authenticated
  using (household_id in (select private.my_owned_household_ids()));

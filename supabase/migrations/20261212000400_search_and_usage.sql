-- Semantic search (pgvector), tags and AI usage accounting.

create table public.embeddings (
  entry_id uuid not null,
  chunk_no int not null default 0,
  household_id uuid not null references public.households (id) on delete cascade,
  content text not null,
  -- Dimension depends on GEMINI_MODEL_EMBED; 768 per DESIGN.md.
  embedding extensions.vector(768) not null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  primary key (entry_id, chunk_no),
  foreign key (entry_id, household_id) references public.entries (id, household_id) on delete cascade
);
create index embeddings_household_idx on public.embeddings (household_id);
create index embeddings_hnsw_idx
  on public.embeddings using hnsw (embedding extensions.vector_cosine_ops);

create table public.tags (
  id uuid primary key default gen_random_uuid(),
  household_id uuid not null references public.households (id) on delete cascade,
  name text not null check (char_length(name) between 1 and 40),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  unique (id, household_id)
);
create unique index tags_name_unique
  on public.tags (household_id, lower(name)) where deleted_at is null;

create table public.entry_tags (
  entry_id uuid not null,
  tag_id uuid not null,
  household_id uuid not null references public.households (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz,
  primary key (entry_id, tag_id),
  foreign key (entry_id, household_id) references public.entries (id, household_id) on delete cascade,
  foreign key (tag_id, household_id) references public.tags (id, household_id) on delete cascade
);

-- One row per Gemini call, for cost tracking and the daily limit.
create table public.ai_usage (
  id bigint generated always as identity primary key,
  household_id uuid not null references public.households (id) on delete cascade,
  user_id uuid references auth.users (id) on delete set null,
  endpoint text not null,                             -- extract, parse-text, ask, classify-batch, embed
  ai_model text not null,
  input_tokens int not null default 0 check (input_tokens >= 0),
  output_tokens int not null default 0 check (output_tokens >= 0),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  deleted_at timestamptz
);
create index ai_usage_household_day_idx on public.ai_usage (household_id, created_at);

select private.track_updates('public.embeddings');
select private.track_updates('public.tags');
select private.track_updates('public.entry_tags');
select private.track_updates('public.ai_usage');

do $$
declare
  t text;
begin
  foreach t in array array['tags', 'entry_tags'] loop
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

-- Embeddings and AI usage are written by Edge Functions only; members may read
-- their household's rows (search runs through an RPC added in task #12).
alter table public.embeddings enable row level security;
revoke all on public.embeddings from anon, authenticated;
grant select on public.embeddings to authenticated;
create policy embeddings_select on public.embeddings
  for select to authenticated
  using (household_id in (select private.my_household_ids()));

alter table public.ai_usage enable row level security;
revoke all on public.ai_usage from anon, authenticated;
grant select on public.ai_usage to authenticated;
create policy ai_usage_select on public.ai_usage
  for select to authenticated
  using (household_id in (select private.my_household_ids()));

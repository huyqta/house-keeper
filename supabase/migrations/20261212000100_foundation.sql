-- HouseKeeper foundation: extensions, enums, helper functions.
-- AI_GUIDE rules: money is integer VND (NUMERIC(14,0)); every table has
-- household_id + RLS; every table has updated_at / deleted_at for sync.

create extension if not exists vector with schema extensions;

-- Private schema: helpers used by RLS policies, not exposed through PostgREST.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated, service_role;

create type public.storage_provider as enum ('gdrive', 'r2');
create type public.member_role as enum ('owner', 'member');
create type public.asset_status as enum ('pending', 'ready');
create type public.entry_kind as enum
  ('receipt', 'bill', 'transfer', 'note', 'family_photo', 'chat_capture');
create type public.entry_source as enum ('camera', 'voice', 'text', 'share', 'zalo_import');
create type public.entry_status as enum ('pending_review', 'confirmed');
create type public.transaction_type as enum ('expense', 'income', 'transfer');
create type public.category_type as enum ('expense', 'income');

-- Keeps updated_at current; the sync engine pulls rows by updated_at.
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- Attaches the updated_at trigger to a table.
create function private.track_updates(tbl regclass)
returns void
language plpgsql
set search_path = ''
as $$
begin
  execute format(
    'create trigger set_updated_at before update on %s
       for each row execute function private.set_updated_at()',
    tbl
  );
end;
$$;

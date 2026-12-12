-- Task #3 acceptance: a user of household A cannot read or write any row of
-- household B (AI_GUIDE rule 6). Run with `supabase test db`.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select plan(45);

-- ---------------------------------------------------------------- fixtures
-- Users: a_owner, a_member (household A), b_owner (household B), outsider.
insert into auth.users (id, email, aud, role) values
  ('aaaaaaaa-0000-0000-0000-000000000001', 'a-owner@test.local', 'authenticated', 'authenticated'),
  ('aaaaaaaa-0000-0000-0000-000000000002', 'a-member@test.local', 'authenticated', 'authenticated'),
  ('bbbbbbbb-0000-0000-0000-000000000001', 'b-owner@test.local', 'authenticated', 'authenticated'),
  ('cccccccc-0000-0000-0000-000000000001', 'outsider@test.local', 'authenticated', 'authenticated');

insert into households (id, name, storage_provider, storage_config) values
  ('a0000000-0000-0000-0000-00000000000a', 'Nhà A', 'r2', '{"secret":"A"}'),
  ('b0000000-0000-0000-0000-00000000000b', 'Nhà B', 'gdrive', '{"secret":"B"}');

insert into members (id, household_id, user_id, display_name, role) values
  ('a1000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-000000000001', 'Minh', 'owner'),
  ('a1000000-0000-0000-0000-000000000002', 'a0000000-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-000000000002', 'Lan', 'member'),
  ('b1000000-0000-0000-0000-000000000001', 'b0000000-0000-0000-0000-00000000000b', 'bbbbbbbb-0000-0000-0000-000000000001', 'Hùng', 'owner');

-- One row of every kind in each household.
create temp table fx as
select hh, h.id as hid from (values ('a'), ('b')) v(hh)
join households h on h.name = 'Nhà ' || upper(v.hh);

insert into assets (id, household_id, sha256, mime, bytes, provider, uploaded_by)
select case hh when 'a' then 'a2000000-0000-0000-0000-000000000001'::uuid else 'b2000000-0000-0000-0000-000000000001'::uuid end,
       hid, repeat(case hh when 'a' then 'a' else 'b' end, 64), 'image/jpeg', 1000, 'r2', null
from fx;

insert into entries (id, household_id, kind, title, source)
select case hh when 'a' then 'a3000000-0000-0000-0000-000000000001'::uuid else 'b3000000-0000-0000-0000-000000000001'::uuid end,
       hid, 'receipt', 'Hóa đơn ' || hh, 'camera'
from fx;

insert into entry_assets (entry_id, asset_id, household_id)
select case hh when 'a' then 'a3000000-0000-0000-0000-000000000001'::uuid else 'b3000000-0000-0000-0000-000000000001'::uuid end,
       case hh when 'a' then 'a2000000-0000-0000-0000-000000000001'::uuid else 'b2000000-0000-0000-0000-000000000001'::uuid end,
       hid
from fx;

insert into transactions (id, household_id, entry_id, type, amount)
select case hh when 'a' then 'a4000000-0000-0000-0000-000000000001'::uuid else 'b4000000-0000-0000-0000-000000000001'::uuid end,
       hid,
       case hh when 'a' then 'a3000000-0000-0000-0000-000000000001'::uuid else 'b3000000-0000-0000-0000-000000000001'::uuid end,
       'expense', 1286000
from fx;

insert into line_items (household_id, transaction_id, name, total)
select hid,
       case hh when 'a' then 'a4000000-0000-0000-0000-000000000001'::uuid else 'b4000000-0000-0000-0000-000000000001'::uuid end,
       'Gạo ST25', 195000
from fx;

insert into tags (id, household_id, name)
select case hh when 'a' then 'a5000000-0000-0000-0000-000000000001'::uuid else 'b5000000-0000-0000-0000-000000000001'::uuid end,
       hid, 'Tết'
from fx;

insert into entry_tags (entry_id, tag_id, household_id)
select case hh when 'a' then 'a3000000-0000-0000-0000-000000000001'::uuid else 'b3000000-0000-0000-0000-000000000001'::uuid end,
       case hh when 'a' then 'a5000000-0000-0000-0000-000000000001'::uuid else 'b5000000-0000-0000-0000-000000000001'::uuid end,
       hid
from fx;

insert into embeddings (entry_id, household_id, content, embedding)
select case hh when 'a' then 'a3000000-0000-0000-0000-000000000001'::uuid else 'b3000000-0000-0000-0000-000000000001'::uuid end,
       hid, 'siêu thị', array_fill(0.1::real, array[768])::vector
from fx;

insert into ai_usage (household_id, endpoint, ai_model) select hid, 'extract', 'test-model' from fx;

-- Helper: act as a given user through PostgREST's role + JWT claims.
create function pg_temp.act_as(uid uuid) returns void language plpgsql as $$
begin
  perform set_config('request.jwt.claims',
    json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  execute 'set local role authenticated';
end;
$$;

-- ------------------------------------------------------ schema-wide checks
select is(
  (select count(*)::int from pg_tables t join pg_class c on c.relname = t.tablename
     and c.relnamespace = 'public'::regnamespace
   where t.schemaname = 'public' and not c.relrowsecurity),
  0,
  'RLS is enabled on every table in public'
);

select is(
  (select count(*)::int from information_schema.columns
   where table_schema = 'public' and column_name = 'household_id'
     and table_name in (select tablename from pg_tables where schemaname = 'public')),
  (select count(*)::int from pg_tables where schemaname = 'public' and tablename <> 'households'),
  'every table except households has household_id'
);

select is(
  (select count(*)::int from information_schema.columns
   where table_schema = 'public' and column_name in ('amount', 'monthly_budget', 'unit_price', 'total')
     and not (data_type = 'numeric' and numeric_scale = 0)),
  0,
  'money columns are NUMERIC(…,0)'
);

select is(
  (select count(*)::int from information_schema.role_table_grants
   where table_schema = 'public' and grantee in ('anon', 'authenticated')
     and privilege_type = 'TRUNCATE'),
  0,
  'API roles cannot TRUNCATE (bypasses RLS)'
);

-- Each new household gets the Vietnamese default categories.
select ok(
  (select count(*) from categories where household_id = 'a0000000-0000-0000-0000-00000000000a') >= 10,
  'new household is seeded with default categories'
);
select ok(
  exists (select 1 from categories where household_id = 'a0000000-0000-0000-0000-00000000000a'
          and name = 'Ăn uống' and type = 'expense')
  and exists (select 1 from categories where household_id = 'a0000000-0000-0000-0000-00000000000a'
          and name = 'Lương' and type = 'income'),
  'default categories include Ăn uống (chi) and Lương (thu)'
);

-- --------------------------------------------- user of A: reads only A rows
select pg_temp.act_as('aaaaaaaa-0000-0000-0000-000000000002');  -- a_member

select is((select count(*)::int from households), 1, 'A member sees only own household');
select is((select count(*)::int from members), 2, 'A member sees only A members');
select is((select count(*)::int from assets), 1, 'assets: only A');
select is((select count(*)::int from entries), 1, 'entries: only A');
select is((select count(*)::int from entry_assets), 1, 'entry_assets: only A');
select is((select count(*)::int from transactions), 1, 'transactions: only A');
select is((select count(*)::int from line_items), 1, 'line_items: only A');
select is((select count(*)::int from tags), 1, 'tags: only A');
select is((select count(*)::int from entry_tags), 1, 'entry_tags: only A');
select is((select count(*)::int from embeddings), 1, 'embeddings: only A');
select is((select count(*)::int from ai_usage), 1, 'ai_usage: only A');
select is(
  (select count(*)::int from categories where household_id <> 'a0000000-0000-0000-0000-00000000000a'),
  0, 'categories: only A'
);
select is(
  (select count(*)::int from entries where household_id = 'b0000000-0000-0000-0000-00000000000b'),
  0, 'filtering by B household_id still returns nothing'
);

-- ------------------------------------------------ user of A: cannot write B
select throws_ok(
  $$insert into entries (household_id, kind, source) values ('b0000000-0000-0000-0000-00000000000b', 'note', 'text')$$,
  '42501', null, 'cannot insert entry into B'
);
select throws_ok(
  $$insert into categories (household_id, name) values ('b0000000-0000-0000-0000-00000000000b', 'Hack')$$,
  '42501', null, 'cannot insert category into B'
);
select throws_ok(
  $$insert into assets (household_id, sha256, mime, bytes, provider, uploaded_by)
    values ('b0000000-0000-0000-0000-00000000000b', repeat('c', 64), 'image/jpeg', 1, 'r2', auth.uid())$$,
  '42501', null, 'cannot register asset in B'
);
select throws_ok(
  $$insert into members (household_id, user_id, display_name)
    values ('b0000000-0000-0000-0000-00000000000b', auth.uid(), 'Kẻ lạ')$$,
  '42501', null, 'cannot join B by inserting a member row'
);

-- Updates/deletes of B rows silently affect nothing.
update entries set title = 'hacked' where household_id = 'b0000000-0000-0000-0000-00000000000b';
update transactions set amount = 1 where household_id = 'b0000000-0000-0000-0000-00000000000b';
delete from line_items where household_id = 'b0000000-0000-0000-0000-00000000000b';

-- Moving an own row into B is rejected by WITH CHECK.
select throws_ok(
  $$update entries set household_id = 'b0000000-0000-0000-0000-00000000000b'
    where id = 'a3000000-0000-0000-0000-000000000001'$$,
  '42501', null, 'cannot move own entry into B'
);

-- Linking own data to B's rows is blocked by composite foreign keys.
select throws_ok(
  $$insert into transactions (household_id, entry_id, type, amount)
    values ('a0000000-0000-0000-0000-00000000000a', 'b3000000-0000-0000-0000-000000000001', 'expense', 1000)$$,
  '23503', null, 'cannot attach a transaction to an entry of B'
);
select throws_ok(
  $$insert into entry_assets (entry_id, asset_id, household_id)
    values ('a3000000-0000-0000-0000-000000000001', 'b2000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a')$$,
  '23503', null, 'cannot link an asset of B'
);

-- Secrets and server-managed columns.
select throws_ok(
  $$select storage_config from households$$,
  '42501', null, 'storage_config is not readable by clients'
);
select throws_ok(
  $$update households set storage_provider = 'gdrive'$$,
  '42501', null, 'storage_provider cannot be changed by clients'
);
select throws_ok(
  $$insert into embeddings (entry_id, household_id, content, embedding)
    values ('a3000000-0000-0000-0000-000000000001', 'a0000000-0000-0000-0000-00000000000a', 'x', array_fill(0::real, array[768])::vector)$$,
  '42501', null, 'embeddings are written by the server only'
);

-- Member (not owner) restrictions inside own household.
update households set name = 'Đổi tên' where id = 'a0000000-0000-0000-0000-00000000000a';
delete from entries where id = 'a3000000-0000-0000-0000-000000000001';
select pg_temp.act_as('aaaaaaaa-0000-0000-0000-000000000002');
select is(
  (select name from households), 'Nhà A', 'member cannot rename household (owner only)'
);
select is(
  (select count(*)::int from entries), 1, 'member cannot hard-delete entries (owner only)'
);

-- Rules enforced by constraints (AI_GUIDE rules 3, 4, 9).
select is(
  (select status::text from entries where id = 'a3000000-0000-0000-0000-000000000001'),
  'pending_review', 'entries default to pending_review'
);
select throws_ok(
  $$insert into transactions (household_id, entry_id, type, amount, account_last4)
    values ('a0000000-0000-0000-0000-00000000000a', 'a3000000-0000-0000-0000-000000000001', 'expense', 1000, '123456789')$$,
  null, null, 'full account numbers are rejected (last 4 only)'
);
select throws_ok(
  $$insert into transactions (household_id, entry_id, type, amount)
    values ('a0000000-0000-0000-0000-00000000000a', 'a3000000-0000-0000-0000-000000000001', 'expense', -5)$$,
  '23514', null, 'negative amounts are rejected (sign comes from type)'
);
select throws_ok(
  $$insert into assets (household_id, sha256, mime, bytes, provider, uploaded_by)
    values ('a0000000-0000-0000-0000-00000000000a', repeat('a', 64), 'image/jpeg', 1000, 'r2', auth.uid())$$,
  '23505', null, 'same file (sha256) cannot be stored twice in a household'
);

-- ---------------------------------------- owner of A: owner-only operations
select pg_temp.act_as('aaaaaaaa-0000-0000-0000-000000000001');
update households set name = 'Nhà Nguyễn' where id = 'a0000000-0000-0000-0000-00000000000a';
select is((select name from households), 'Nhà Nguyễn', 'owner can rename household');
select lives_ok(
  $$delete from line_items where household_id = 'a0000000-0000-0000-0000-00000000000a'$$,
  'owner can hard-delete own rows'
);
update households set name = 'hacked' where id = 'b0000000-0000-0000-0000-00000000000b';

-- ----------------------------------------------------- outsider and anon
select pg_temp.act_as('cccccccc-0000-0000-0000-000000000001');
select is((select count(*)::int from households), 0, 'outsider sees no households');
select is((select count(*)::int from entries), 0, 'outsider sees no entries');

reset role;
set local role anon;
select throws_ok($$select count(*) from entries$$, '42501', null, 'anon cannot read entries');
select throws_ok($$select id from households$$, '42501', null, 'anon cannot read households');

-- ------------------------------------------- B data untouched (as superuser)
reset role;
select is(
  (select title from entries where id = 'b3000000-0000-0000-0000-000000000001'),
  'Hóa đơn b', 'B entry title unchanged'
);
select is(
  (select amount from transactions where id = 'b4000000-0000-0000-0000-000000000001'),
  1286000::numeric, 'B amount unchanged'
);
select is(
  (select count(*)::int from line_items where household_id = 'b0000000-0000-0000-0000-00000000000b'),
  1, 'B line items not deleted'
);
select is(
  (select name from households where id = 'b0000000-0000-0000-0000-00000000000b'),
  'Nhà B', 'B household not renamed by A owner'
);

select * from finish();
rollback;

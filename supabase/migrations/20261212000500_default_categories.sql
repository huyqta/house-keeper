-- Vietnamese default categories, inserted for every new household.
-- Names are user-facing data (editable per household), not UI strings.

create function private.seed_default_categories(hid uuid)
returns void
language sql
security definer
set search_path = ''
as $$
  insert into public.categories (household_id, name, type, icon, position)
  values
    (hid, 'Ăn uống',              'expense', 'food',      10),
    (hid, 'Đi chợ',               'expense', 'food',      20),
    (hid, 'Giáo dục',             'expense', 'education', 30),
    (hid, 'Đi lại',               'expense', 'transport', 40),
    (hid, 'Điện, nước, internet', 'expense', 'utilities', 50),
    (hid, 'Nhà cửa',              'expense', 'utilities', 60),
    (hid, 'Sức khỏe',             'expense', 'education', 70),
    (hid, 'Mua sắm',              'expense', 'transport', 80),
    (hid, 'Giải trí',             'expense', 'transport', 90),
    (hid, 'Hiếu hỉ',              'expense', 'utilities', 100),
    (hid, 'Khác',                 'expense', 'utilities', 110),
    (hid, 'Lương',                'income',  'income',    200),
    (hid, 'Thu nhập khác',        'income',  'income',    210)
$$;
revoke all on function private.seed_default_categories(uuid) from public;

create function private.on_household_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.seed_default_categories(new.id);
  return new;
end;
$$;

create trigger seed_categories after insert on public.households
  for each row execute function private.on_household_created();

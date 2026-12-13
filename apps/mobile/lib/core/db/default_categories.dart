/// Vietnamese default categories; mirrors
/// `supabase/migrations/20261212000500_default_categories.sql`.
/// These are user-editable data, not UI strings.
const List<({String name, String type, String icon, int position})>
defaultCategories = [
  (name: 'Ăn uống', type: 'expense', icon: 'food', position: 10),
  (name: 'Đi chợ', type: 'expense', icon: 'food', position: 20),
  (name: 'Giáo dục', type: 'expense', icon: 'education', position: 30),
  (name: 'Đi lại', type: 'expense', icon: 'transport', position: 40),
  (
    name: 'Điện, nước, internet',
    type: 'expense',
    icon: 'utilities',
    position: 50,
  ),
  (name: 'Nhà cửa', type: 'expense', icon: 'utilities', position: 60),
  (name: 'Sức khỏe', type: 'expense', icon: 'education', position: 70),
  (name: 'Mua sắm', type: 'expense', icon: 'transport', position: 80),
  (name: 'Giải trí', type: 'expense', icon: 'transport', position: 90),
  (name: 'Hiếu hỉ', type: 'expense', icon: 'utilities', position: 100),
  (name: 'Khác', type: 'expense', icon: 'utilities', position: 110),
  (name: 'Lương', type: 'income', icon: 'income', position: 200),
  (name: 'Thu nhập khác', type: 'income', icon: 'income', position: 210),
];

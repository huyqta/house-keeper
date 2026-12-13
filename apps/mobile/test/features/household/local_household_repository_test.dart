import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/db/default_categories.dart';
import 'package:housekeeper/features/household/data/local_household_repository.dart';

void main() {
  late AppDatabase db;
  late LocalHouseholdRepository repo;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = LocalHouseholdRepository(db);
  });
  tearDown(() => db.close());

  Future<void> ensure() => repo.ensureLocalHousehold(
    defaultHouseholdName: 'Nhà của tôi',
    defaultMemberName: 'Tôi',
  );

  test(
    'first launch creates household, owner and default categories',
    () async {
      await ensure();
      expect(await db.select(db.households).get(), hasLength(1));
      final members = await db.select(db.members).get();
      expect(members.single.role, 'owner');
      final cats = await db.select(db.categories).get();
      expect(cats, hasLength(defaultCategories.length));
      expect(cats.map((c) => c.name), containsAll(['Ăn uống', 'Lương']));
    },
  );

  test('is idempotent across launches', () async {
    final a = await repo.ensureLocalHousehold(
      defaultHouseholdName: 'Nhà của tôi',
      defaultMemberName: 'Tôi',
    );
    final b = await repo.ensureLocalHousehold(
      defaultHouseholdName: 'Khác',
      defaultMemberName: 'Khác',
    );
    expect(b, a);
    expect(
      await db.select(db.categories).get(),
      hasLength(defaultCategories.length),
    );
  });

  test('rename updates household and owner name', () async {
    final h = await repo.ensureLocalHousehold(
      defaultHouseholdName: 'Nhà của tôi',
      defaultMemberName: 'Tôi',
    );
    await repo.rename(
      householdId: h.id,
      householdName: 'Nhà Nguyễn',
      memberName: 'Minh',
    );
    final w = await repo.watch(h.id).first;
    expect(w.name, 'Nhà Nguyễn');
    expect(w.memberName, 'Minh');
  });
}

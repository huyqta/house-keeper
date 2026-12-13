import 'package:drift/drift.dart';
import 'package:housekeeper/core/db/app_database.dart';
import 'package:housekeeper/core/db/default_categories.dart';
import 'package:housekeeper/core/utils/uuid_v7.dart';
import 'package:housekeeper/features/household/domain/household.dart';

/// Device-only household until sign-in arrives (task #4); see DECISIONS.md.
class LocalHouseholdRepository implements HouseholdRepository {
  const new(this._db);

  final AppDatabase _db;

  @override
  Future<LocalHousehold> ensureLocalHousehold({
    required String defaultHouseholdName,
    required String defaultMemberName,
  }) {
    return _db.transaction(() async {
      final existing = await _current();
      if (existing != null) return existing;

      final householdId = uuidV7();
      final memberId = uuidV7();
      await _db
          .into(_db.households)
          .insert(
            HouseholdsCompanion.insert(
              id: householdId,
              name: defaultHouseholdName,
            ),
          );
      await _db
          .into(_db.members)
          .insert(
            MembersCompanion.insert(
              id: memberId,
              householdId: householdId,
              displayName: defaultMemberName,
              role: const Value('owner'),
            ),
          );
      await _db.batch((b) {
        b.insertAll(_db.categories, [
          for (final c in defaultCategories)
            CategoriesCompanion.insert(
              id: uuidV7(),
              householdId: householdId,
              name: c.name,
              type: Value(c.type),
              icon: Value(c.icon),
              position: Value(c.position),
            ),
        ]);
      });
      return LocalHousehold(
        id: householdId,
        name: defaultHouseholdName,
        memberId: memberId,
        memberName: defaultMemberName,
      );
    });
  }

  Future<LocalHousehold?> _current() async {
    final q =
        _db.select(_db.households).join([
            innerJoin(
              _db.members,
              _db.members.householdId.equalsExp(_db.households.id) &
                  _db.members.role.equals('owner'),
            ),
          ])
          ..where(_db.households.deletedAt.isNull())
          ..orderBy([OrderingTerm.asc(_db.households.createdAt)])
          ..limit(1);
    final row = await q.getSingleOrNull();
    return row == null ? null : _map(row);
  }

  LocalHousehold _map(TypedResult row) {
    final h = row.readTable(_db.households);
    final m = row.readTable(_db.members);
    return LocalHousehold(
      id: h.id,
      name: h.name,
      memberId: m.id,
      memberName: m.displayName,
    );
  }

  @override
  Stream<LocalHousehold> watch(String householdId, {String? memberId}) {
    final q = _db.select(_db.households).join([
      innerJoin(
        _db.members,
        _db.members.householdId.equalsExp(_db.households.id) &
            _memberFilter(memberId),
      ),
    ])..where(_db.households.id.equals(householdId));
    return q.watchSingle().map(_map);
  }

  @override
  Future<void> rename({
    required String householdId,
    required String householdName,
    required String memberName,
    String? memberId,
  }) {
    final now = DateTime.now();
    return _db.transaction(() async {
      await (_db.update(
        _db.households,
      )..where((h) => h.id.equals(householdId))).write(
        HouseholdsCompanion(name: Value(householdName), updatedAt: Value(now)),
      );
      await (_db.update(_db.members)..where(
            (m) => m.householdId.equals(householdId) & _memberFilter(memberId),
          ))
          .write(
            MembersCompanion(
              displayName: Value(memberName),
              updatedAt: Value(now),
            ),
          );
    });
  }

  Expression<bool> _memberFilter(String? memberId) => memberId == null
      ? _db.members.role.equals('owner')
      : _db.members.id.equals(memberId);
}

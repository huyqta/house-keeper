import 'package:drift/drift.dart';

// Local mirror of the server schema (supabase/migrations). Column names match
// Postgres so the sync engine (task #5) can map rows 1:1. Money is INTEGER
// VND; dates without time are ISO text (YYYY-MM-DD).

mixin SyncColumns on Table {
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get updatedAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get deletedAt => dateTime().nullable()();
}

@DataClassName('HouseholdRow')
class Households extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get currency => text().withDefault(const Constant('VND'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('MemberRow')
class Members extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get displayName => text()();

  /// `owner` | `member`
  TextColumn get role => text().withDefault(const Constant('member'))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('CategoryRow')
class Categories extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get name => text()();

  /// `expense` | `income`
  TextColumn get type => text().withDefault(const Constant('expense'))();

  /// Tone key: food, education, transport, income, utilities.
  TextColumn get icon => text().nullable()();
  IntColumn get monthlyBudget => integer().nullable()();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('EntryRow')
class Entries extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();

  /// receipt | bill | transfer | note | family_photo | chat_capture
  TextColumn get kind => text()();
  TextColumn get title => text().nullable()();
  TextColumn get bodyText => text().nullable()();
  TextColumn get occurredOn => text().nullable()();

  /// camera | voice | text | share | zalo_import
  TextColumn get source => text()();

  /// pending_review | confirmed (AI_GUIDE rule 4)
  TextColumn get status =>
      text().withDefault(const Constant('pending_review'))();
  TextColumn get createdBy => text().nullable()();

  /// AI extraction (v3). Same columns as the server; `ai_raw` is JSON text.
  TextColumn get aiModel => text().nullable()();
  RealColumn get aiConfidence => real().nullable()();
  TextColumn get aiRaw => text().nullable()();

  /// Device-only: `queued` | `done` | `failed` (null = not from AI).
  TextColumn get aiState => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

@DataClassName('TransactionRow')
class Transactions extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get entryId => text().references(Entries, #id)();

  /// expense | income | transfer
  TextColumn get type => text()();

  /// Integer VND, never negative; the sign comes from [type].
  // Drift idiom: the check references the column itself.
  // ignore: recursive_getters
  IntColumn get amount => integer().check(amount.isBiggerOrEqualValue(0))();
  TextColumn get currency => text().withDefault(const Constant('VND'))();
  TextColumn get categoryId => text().nullable().references(Categories, #id)();
  TextColumn get memberId => text().nullable().references(Members, #id)();
  TextColumn get merchant => text().nullable()();
  TextColumn get paidOn => text()();
  TextColumn get paymentMethod => text().nullable()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// Pending changes to push to the server (AI_GUIDE "Ngoại tuyến và đồng bộ").
@DataClassName('OutboxRow')
class Outbox extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// upsert | delete | asset_upload
  TextColumn get op => text()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  TextColumn get payload => text()();
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextTryAt => dateTime().withDefault(currentDateAndTime)();
  DateTimeColumn get createdAt => dateTime().withDefault(currentDateAndTime)();
}

/// Device-only username/password accounts until OAuth arrives (task #4).
/// Each account is one member of the local household. Only a salted
/// PBKDF2 hash is stored, never the password; see DECISIONS.md.
@DataClassName('LocalAccountRow')
class LocalAccounts extends Table {
  TextColumn get id => text()();

  /// Lower-case, 3–32 chars of [a-z0-9._-].
  TextColumn get username => text().unique()();
  TextColumn get memberId => text().references(Members, #id)();

  /// Hex-encoded PBKDF2-HMAC-SHA256 output and salt.
  TextColumn get passwordHash => text()();
  TextColumn get salt => text()();
  IntColumn get iterations => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get lastLoginAt => dateTime().nullable()();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

/// The remembered sign-in: at most one row.
@DataClassName('LocalSessionRow')
class LocalSessions extends Table {
  TextColumn get accountId => text().references(LocalAccounts, #id)();
  DateTimeColumn get createdAt => dateTime()();

  @override
  Set<Column<Object>> get primaryKey => {accountId};
}

/// A photo stored once per household (AI_GUIDE rule 3), kept in the app's
/// documents folder until sync uploads it.
@DataClassName('AssetRow')
class Assets extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();

  /// Hex SHA-256 of the prepared (EXIF-free, ≤ 2048 px) JPEG.
  TextColumn get sha256 => text()();
  TextColumn get mime => text()();
  IntColumn get bytes => integer()();
  IntColumn get width => integer().nullable()();
  IntColumn get height => integer().nullable()();

  /// Device-only: file name inside the app's `assets/` folder.
  TextColumn get localPath => text()();

  @override
  Set<Column<Object>> get primaryKey => {id};

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {householdId, sha256},
  ];
}

@DataClassName('EntryAssetRow')
class EntryAssets extends Table with SyncColumns {
  TextColumn get entryId => text().references(Entries, #id)();
  TextColumn get assetId => text().references(Assets, #id)();
  TextColumn get householdId => text().references(Households, #id)();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {entryId, assetId};
}

/// Receipt lines read by AI. Money is integer VND.
@DataClassName('LineItemRow')
class LineItems extends Table with SyncColumns {
  TextColumn get id => text()();
  TextColumn get householdId => text().references(Households, #id)();
  TextColumn get transactionId => text().references(Transactions, #id)();
  TextColumn get name => text()();
  RealColumn get qty => real().nullable()();
  IntColumn get unitPrice => integer().nullable()();
  IntColumn get total => integer().nullable()();
  IntColumn get position => integer().withDefault(const Constant(0))();

  @override
  Set<Column<Object>> get primaryKey => {id};
}

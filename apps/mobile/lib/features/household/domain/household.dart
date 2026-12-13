import 'package:meta/meta.dart';

/// The household this device works with, plus the current member.
@immutable
class LocalHousehold {
  const new({
    required this.id,
    required this.name,
    required this.memberId,
    required this.memberName,
  });

  final String id;
  final String name;
  final String memberId;
  final String memberName;

  @override
  bool operator ==(Object other) =>
      other is LocalHousehold &&
      other.id == id &&
      other.name == name &&
      other.memberId == memberId &&
      other.memberName == memberName;

  @override
  int get hashCode => Object.hash(id, name, memberId, memberName);
}

abstract interface class HouseholdRepository {
  /// Returns the device's household, creating it (with the owner member and
  /// default categories) on first launch.
  Future<LocalHousehold> ensureLocalHousehold({
    required String defaultHouseholdName,
    required String defaultMemberName,
  });

  /// Household plus [memberId] (the signed-in member; owner when null).
  Stream<LocalHousehold> watch(String householdId, {String? memberId});

  /// Renames the household and [memberId] (owner when null).
  Future<void> rename({
    required String householdId,
    required String householdName,
    required String memberName,
    String? memberId,
  });
}

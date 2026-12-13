import 'package:housekeeper/core/theme/app_colors.dart';
import 'package:housekeeper/core/utils/money.dart';
import 'package:meta/meta.dart';

enum TxType { expense, income }

enum EntrySource { camera, voice, text, share, zaloImport }

enum EntryStatus { pendingReview, confirmed }

/// Ledger filter chips (mockup 4).
enum LedgerFilter { all, expense, income, pending, zalo }

@immutable
class Category {
  const new({
    required this.id,
    required this.name,
    required this.type,
    required this.tone,
    this.monthlyBudget,
  });

  final String id;
  final String name;
  final TxType type;
  final CategoryToneKey tone;
  final Money? monthlyBudget;

  /// First letter for the 40×40 category tile ("Ă" for Ăn uống).
  String get initial =>
      name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();

  @override
  bool operator ==(Object other) =>
      other is Category &&
      other.id == id &&
      other.name == name &&
      other.type == type &&
      other.tone == tone &&
      other.monthlyBudget == monthlyBudget;

  @override
  int get hashCode => Object.hash(id, name, type, tone, monthlyBudget);
}

/// One ledger row: an entry with its (single) transaction.
class LedgerEntry {
  const new({
    required this.id,
    required this.title,
    required this.amount,
    required this.type,
    required this.date,
    required this.source,
    required this.status,
    this.category,
    this.memberName,
    this.note,
  });

  final String id;
  final String title;
  final Money amount;
  final TxType type;
  final DateTime date;
  final EntrySource source;
  final EntryStatus status;
  final Category? category;
  final String? memberName;
  final String? note;

  bool get isIncome => type == TxType.income;
  bool get isPending => status == EntryStatus.pendingReview;
}

/// Data typed by the user for a new or edited entry.
class EntryDraft {
  const new({
    required this.title,
    required this.amount,
    required this.type,
    required this.date,
    this.categoryId,
    this.note,
  });

  final String title;
  final Money amount;
  final TxType type;
  final DateTime date;
  final String? categoryId;
  final String? note;
}

/// Month totals computed by SQL (AI_GUIDE rule 5).
class MonthSummary {
  const new({
    required this.expense,
    required this.income,
    required this.budget,
    required this.pendingCount,
  });

  static const empty = MonthSummary(
    expense: Money.zero,
    income: Money.zero,
    budget: Money.zero,
    pendingCount: 0,
  );

  final Money expense;
  final Money income;

  /// Sum of category monthly budgets; zero when none are set.
  final Money budget;
  final int pendingCount;

  /// 0–1+ share of the budget used, or null without a budget.
  double? get budgetUsed => budget.vnd == 0 ? null : expense.vnd / budget.vnd;
}

class CategorySpend {
  const new({required this.category, required this.amount});

  final Category category;
  final Money amount;
}

import 'package:housekeeper/core/utils/money.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:meta/meta.dart';

/// Where a captured photo is in the AI pipeline.
enum AiState {
  /// Waiting for a key, a connection or its turn.
  queued,
  done,
  failed;

  static AiState parse(String? s) =>
      values.firstWhere((v) => v.name == s, orElse: () => AiState.done);
}

@immutable
class ReviewLine {
  const new({required this.name, this.qty, this.total});

  final String name;
  final double? qty;
  final Money? total;
}

/// Everything the review screen (/review) shows for one captured entry.
@immutable
class ReviewItem {
  const new({
    required this.entryId,
    required this.confirmed,
    required this.aiState,
    required this.imageFile,
    required this.type,
    required this.amount,
    required this.date,
    this.aiError,
    this.extraction,
    this.merchant,
    this.categoryId,
    this.memberId,
    this.paymentMethod,
    this.lines = const [],
    this.lineSum,
  });

  final String entryId;
  final bool confirmed;
  final AiState aiState;

  /// Name of a `GeminiErrorCode` when [aiState] is failed.
  final String? aiError;

  /// File name of the photo in the app's asset folder.
  final String? imageFile;

  /// Checked AI output with per-field confidence (null until analysed).
  final Extraction? extraction;

  // Current values (AI suggestion or the user's edits).
  final TxType type;
  final Money amount;
  final DateTime date;
  final String? merchant;
  final String? categoryId;
  final String? memberId;
  final String? paymentMethod;
  final List<ReviewLine> lines;

  /// Sum of line totals, computed in SQL (rule 5); null without lines.
  final Money? lineSum;

  /// Line items agree with the total (within 1%).
  bool? get linesMatchTotal {
    final sum = lineSum;
    if (sum == null || amount.vnd == 0) return null;
    return (sum.vnd - amount.vnd).abs() <= amount.vnd * 0.01;
  }

  /// Fields the user should look at (unsure AI values).
  int get unsureCount {
    final e = extraction;
    if (e == null) return 0;
    return [
      e.total,
      e.merchant,
      e.date,
      e.category,
      e.paymentMethod,
    ].where((v) => v.isUnsure).length;
  }
}

/// What the user saves on the review screen.
@immutable
class ReviewEdits {
  const new({
    required this.type,
    required this.amount,
    required this.merchant,
    required this.date,
    this.categoryId,
    this.memberId,
    this.paymentMethod,
  });

  final TxType type;
  final Money amount;
  final String merchant;
  final DateTime date;
  final String? categoryId;
  final String? memberId;
  final String? paymentMethod;
}

@immutable
class MemberOption {
  const new(this.id, this.name);

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      other is MemberOption && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// Result of adding one photo.
@immutable
class CaptureResult {
  const new(this.entryId, {this.duplicate = false});

  final String entryId;

  /// The same photo was already in the household: [entryId] is the
  /// existing entry and nothing new was stored (rule 3).
  final bool duplicate;
}

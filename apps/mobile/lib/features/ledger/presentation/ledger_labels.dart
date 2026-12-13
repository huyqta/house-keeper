import 'package:housekeeper/core/utils/date_vi.dart';
import 'package:housekeeper/features/ledger/domain/ledger_models.dart';
import 'package:housekeeper/l10n/app_localizations.dart';

/// Localised display helpers shared by ledger and dashboard.
extension LedgerLabels on AppLocalizations {
  String sourceLabel(EntrySource s) => switch (s) {
    EntrySource.camera => sourceCamera,
    EntrySource.voice => sourceVoice,
    EntrySource.text => sourceText,
    EntrySource.share => sourceShare,
    EntrySource.zaloImport => sourceZalo,
  };

  /// "Ăn uống · Minh · giọng nói" or "Chờ duyệt · từ Zalo".
  String entrySubtitle(LedgerEntry e) {
    if (e.isPending) return '$pendingReview · ${sourceLabel(e.source)}';
    return [
      e.category?.name ?? uncategorized,
      ?e.memberName,
      sourceLabel(e.source),
    ].join(' · ');
  }

  /// "Hôm nay, 12/12", "Hôm qua, 11/12", otherwise "10/12".
  String dayHeader(DateTime day, DateTime today) {
    final d = DateVi.dateOnly(day);
    final t = DateVi.dateOnly(today);
    final label = DateVi.dayMonth(d);
    if (d == t) return this.today(label);
    if (d == t.subtract(const Duration(days: 1))) return yesterday(label);
    return label;
  }

  String greeting(DateTime now, String name) => switch (now.hour) {
    < 11 => greetingMorning(name),
    < 18 => greetingAfternoon(name),
    _ => greetingEvening(name),
  };
}

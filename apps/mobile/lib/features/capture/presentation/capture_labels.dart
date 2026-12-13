import 'package:housekeeper/features/capture/data/gemini_client.dart';
import 'package:housekeeper/features/capture/domain/extraction.dart';
import 'package:housekeeper/l10n/app_localizations.dart';

extension CaptureLabels on AppLocalizations {
  String aiError(String? code) =>
      switch (GeminiErrorCode.values.where((c) => c.name == code).firstOrNull) {
        GeminiErrorCode.invalidKey => aiErrorInvalidKey,
        GeminiErrorCode.quota => aiErrorQuota,
        GeminiErrorCode.network => aiErrorNetwork,
        GeminiErrorCode.badOutput => aiErrorBadOutput,
        GeminiErrorCode.server || null => aiErrorServer,
      };

  String docType(DocType? t) => switch (t) {
    DocType.retailReceipt => docRetailReceipt,
    DocType.utilityBill => docUtilityBill,
    DocType.bankTransfer => docBankTransfer,
    DocType.other => docOther,
    null => docPhoto,
  };

  String paymentMethod(String m) => switch (m) {
    'cash' => payCash,
    'card' => payCard,
    'bank_transfer' => payBankTransfer,
    'ewallet' => payEwallet,
    _ => payUnknown,
  };
}
